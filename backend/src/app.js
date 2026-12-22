import { randomUUID } from 'node:crypto';
import { hashPassword, verifyPassword, signToken, verifyToken, checkPasswordPolicy, randomPassword } from './security.js';
import { RateLimiter } from './ratelimit.js';
import { DAYS, todayStr, isDate, buildFees, division, publicUser } from './domain.js';

class HttpError extends Error { constructor(status, message) { super(message); this.status = status; } }
const bad = (m) => new HttpError(400, m);
const forbid = (m = 'You are not allowed to do this') => new HttpError(403, m);
const missing = (m = 'Not found') => new HttpError(404, m);
const clash = (m) => new HttpError(409, m);
const str = (v, max = 500) => (typeof v === 'string' ? v.trim().slice(0, max) : '');
const TEST_TYPES = ['WEEKLY', 'MONTHLY', 'EXAM'];
const STAFF = ['PRINCIPAL', 'OFFICE', 'TEACHER'];
const ADMIN = ['PRINCIPAL', 'OFFICE'];
const ANY = ['PRINCIPAL', 'OFFICE', 'TEACHER', 'PARENT'];
const TOKEN_TTL = 6 * 3600 * 1000;
const pct = (a, b) => (b ? Math.round((a / b) * 10000) / 100 : 0);

export function createApp({ repo, secret, now = Date.now, kdfCost = 16384, rateLimit = { max: 5, windowMs: 15 * 60_000 } }) {
  if (!secret) throw new Error('secret is required');
  const limiter = new RateLimiter({ ...rateLimit, now });
  const routes = [];
  const route = (method, path, roles, fn) => {
    const keys = []; const rx = new RegExp('^' + path.replace(/:(\w+)/g, (_, k) => { keys.push(k); return '([^/]+)'; }) + '$');
    routes.push({ method, rx, keys, roles, fn });
  };
  const today = () => todayStr(now());

  // ---------- shared helpers ----------
  const classExists = async (name) => Boolean(await repo.findOne('classes', { name }));
  const requireClass = async (name) => { if (!(await classExists(str(name, 20)))) throw bad('Unknown class'); return str(name, 20); };
  const studentAccess = (u, studentId) => { if (u.role === 'PARENT' && u.studentId !== studentId) throw forbid(); };
  const classAccess = async (u, cls) => {
    if (u.role !== 'PARENT') return;
    const s = await repo.findOne('students', { id: u.studentId });
    if (!s || s.class !== cls) throw forbid();
  };
  const feeTotals = (fees) => fees.reduce((t, f) => {
    if (f.status === 'PAID') t.paid += f.amount; else if (f.status === 'DUE') t.due += f.amount; else if (f.status === 'UPCOMING') t.upcoming += f.amount;
    return t;
  }, { paid: 0, due: 0, upcoming: 0 });
  async function attendanceSummary(student) {
    const recs = await repo.find('attendance', { class: student.class });
    const absentDates = recs.filter((r) => r.absent.includes(student.id)).map((r) => r.date).sort();
    const total = recs.length; const present = total - absentDates.length;
    return { total, present, percent: total ? Math.round((present / total) * 100) : 0, absentDates };
  }
  const withSeq = async (name, doc) => ({ ...doc, seq: await repo.next(name) });

  // ---------- public ----------
  route('GET', '/health', null, async () => ({ status: 200, body: { ok: true, time: new Date(now()).toISOString() } }));

  route('POST', '/auth/login', null, async ({ body, ip }) => {
    const userId = str(body?.userId, 60); const password = typeof body?.password === 'string' ? body.password : '';
    const key = `${ip}|${userId.toLowerCase()}`;
    if (limiter.blocked(key)) throw new HttpError(429, 'Too many attempts. Please wait a few minutes and try again.');
    const user = userId ? await repo.findOne('users', { id: userId }) : null;
    const ok = user ? await verifyPassword(password, user.hash) : (await verifyPassword(password, 'scrypt$1024$AAAA$AAAA'), false);
    if (!ok) { limiter.fail(key); throw new HttpError(401, 'User ID or password is wrong'); }
    limiter.reset(key);
    const token = signToken({ sub: user.id, role: user.role }, secret, now(), TOKEN_TTL);
    return { status: 200, body: { token, user: publicUser(user) } };
  });

  // ---------- account ----------
  route('GET', '/me', ANY, async ({ user }) => ({ status: 200, body: { user: publicUser(user) } }));

  route('POST', '/auth/change-password', ANY, async ({ user, body }) => {
    if (!(await verifyPassword(String(body?.oldPassword ?? ''), user.hash))) throw forbid('Current password is wrong');
    if (!checkPasswordPolicy(body?.newPassword)) throw bad('New password needs 8 or more characters with a letter and a number');
    await repo.update('users', { id: user.id }, { hash: await hashPassword(body.newPassword, kdfCost) });
    return { status: 200, body: {} };
  });

  // ---------- classes and students ----------
  route('GET', '/classes', STAFF, async () => {
    const classes = await repo.find('classes', {}); const students = await repo.find('students', {});
    const out = classes.map((c) => ({ name: c.name, students: students.filter((s) => s.class === c.name).length }));
    out.sort((a, b) => parseInt(a.name) - parseInt(b.name) || a.name.localeCompare(b.name));
    return { status: 200, body: { classes: out } };
  });

  route('GET', '/students', STAFF, async ({ query }) => {
    let list = await repo.find('students', query.class ? { class: str(query.class, 20) } : {});
    const q = str(query.q, 60).toLowerCase();
    if (q) list = list.filter((s) => s.name.toLowerCase().includes(q) || s.admNo.toLowerCase().includes(q));
    list.sort((a, b) => a.class.localeCompare(b.class) || a.roll - b.roll);
    return { status: 200, body: { students: list } };
  });

  route('POST', '/students', ADMIN, async ({ body }) => {
    const name = str(body?.name, 80); const parentName = str(body?.parentName, 80); const parentPhone = str(body?.parentPhone, 15);
    if (name.length < 2) throw bad('Student name is required');
    if (parentName.length < 2) throw bad('Parent name is required');
    if (!/^\d{10}$/.test(parentPhone)) throw bad('Parent phone must be 10 digits');
    const cls = await requireClass(body?.class);
    const inClass = await repo.find('students', { class: cls });
    const all = await repo.find('students', {});
    const nextNo = Math.max(2300, ...all.map((s) => parseInt(s.admNo.slice(4), 10) || 0)) + 1;
    const student = { id: randomUUID(), admNo: `ADM-${nextNo}`, name, class: cls, roll: Math.max(0, ...inClass.map((s) => s.roll)) + 1, parentName, parentPhone };
    const tempPassword = randomPassword();
    await repo.insert('students', student);
    await repo.insert('users', { id: student.admNo, name: parentName, role: 'PARENT', studentId: student.id, hash: await hashPassword(tempPassword, kdfCost) });
    await repo.insertMany('fees', buildFees(student, now(), { pastStatus: 'NA', currentStatus: 'DUE', newId: randomUUID }));
    return { status: 201, body: { student, login: { userId: student.admNo, tempPassword } } };
  });

  route('GET', '/students/:id', ANY, async ({ user, params }) => {
    studentAccess(user, params.id);
    const student = await repo.findOne('students', { id: params.id });
    if (!student) throw missing('Student not found');
    const fees = await repo.find('fees', { studentId: student.id });
    return { status: 200, body: { student, attendance: await attendanceSummary(student), fees: feeTotals(fees) } };
  });

  // ---------- attendance ----------
  route('POST', '/attendance', STAFF, async ({ user, body }) => {
    const cls = await requireClass(body?.class);
    if (!isDate(body?.date)) throw bad('Date must look like 2026-12-22');
    if (body.date > today()) throw bad('Attendance cannot be marked for a future date');
    const absent = Array.isArray(body?.absent) ? [...new Set(body.absent)] : null;
    if (!absent) throw bad('absent must be a list of student ids');
    const students = await repo.find('students', { class: cls });
    const ids = new Set(students.map((s) => s.id));
    if (absent.some((id) => !ids.has(id))) throw bad('Some students do not belong to this class');
    await repo.remove('attendance', { class: cls, date: body.date });
    const rec = { id: randomUUID(), class: cls, date: body.date, absent, presentCount: students.length - absent.length, absentCount: absent.length, by: user.id, at: now() };
    await repo.insert('attendance', rec);
    return { status: 200, body: { class: cls, date: body.date, present: rec.presentCount, absent: rec.absentCount } };
  });

  route('GET', '/attendance', STAFF, async ({ query }) => {
    const rec = await repo.findOne('attendance', { class: str(query.class, 20), date: str(query.date, 10) });
    return { status: 200, body: { record: rec } };
  });

  route('GET', '/attendance/student/:id', ANY, async ({ user, params }) => {
    studentAccess(user, params.id);
    const s = await repo.findOne('students', { id: params.id });
    if (!s) throw missing('Student not found');
    return { status: 200, body: await attendanceSummary(s) };
  });

  // ---------- fees ----------
  route('GET', '/fees', ['PRINCIPAL', 'OFFICE', 'PARENT'], async ({ user, query }) => {
    const f = {};
    if (user.role === 'PARENT') f.studentId = user.studentId; else if (query.studentId) f.studentId = str(query.studentId, 60);
    if (query.status) f.status = str(query.status, 12);
    if (query.class) f.class = str(query.class, 20);
    if (query.month) f.month = str(query.month, 7);
    const fees = await repo.find('fees', f);
    const students = await repo.find('students', {}); const byId = new Map(students.map((s) => [s.id, s]));
    const rows = fees.map((x) => ({ ...x, studentName: byId.get(x.studentId)?.name, admNo: byId.get(x.studentId)?.admNo }));
    rows.sort((a, b) => a.month.localeCompare(b.month) || (a.studentName || '').localeCompare(b.studentName || ''));
    return { status: 200, body: { fees: rows, totals: feeTotals(fees) } };
  });

  route('POST', '/fees/:id/collect', ADMIN, async ({ user, params }) => {
    const fee = await repo.findOne('fees', { id: params.id });
    if (!fee) throw missing('Fee record not found');
    if (fee.status === 'PAID') throw clash('This fee is already paid');
    if (fee.status === 'NA') throw clash('No fee is due for this month');
    const no = 1000 + (await repo.next('receipt'));
    const paidOn = today();
    await repo.update('fees', { id: fee.id }, { status: 'PAID', paidOn, receiptNo: no, collectedBy: user.id });
    const s = await repo.findOne('students', { id: fee.studentId });
    return { status: 200, body: { fee: { ...fee, status: 'PAID', paidOn, receiptNo: no }, receipt: { no, amount: fee.amount, date: paidOn, month: fee.month, studentId: fee.studentId, studentName: s?.name, class: fee.class } } };
  });

  // ---------- tests and marks ----------
  route('POST', '/tests', STAFF, async ({ user, body }) => {
    const cls = await requireClass(body?.class);
    const subject = str(body?.subject, 40); const exam = str(body?.exam, 60);
    if (!subject) throw bad('Subject is required');
    if (!exam) throw bad('Exam name is required');
    if (!TEST_TYPES.includes(body?.type)) throw bad('Type must be WEEKLY, MONTHLY or EXAM');
    if (typeof body?.max !== 'number' || !(body.max > 0) || body.max > 1000) throw bad('Maximum marks must be between 1 and 1000');
    if (!isDate(body?.date)) throw bad('Date must look like 2026-12-22');
    const test = { id: randomUUID(), class: cls, subject, type: body.type, exam, max: body.max, date: body.date, by: user.id };
    await repo.insert('tests', test);
    return { status: 201, body: { test } };
  });

  route('GET', '/tests', ANY, async ({ user, query }) => {
    let cls = str(query.class, 20);
    if (user.role === 'PARENT') { const s = await repo.findOne('students', { id: user.studentId }); cls = s.class; }
    const tests = await repo.find('tests', cls ? { class: cls } : {});
    tests.sort((a, b) => b.date.localeCompare(a.date));
    return { status: 200, body: { tests } };
  });

  route('POST', '/tests/:id/marks', STAFF, async ({ params, body }) => {
    const test = await repo.findOne('tests', { id: params.id });
    if (!test) throw missing('Test not found');
    const marks = body?.marks;
    if (!marks || typeof marks !== 'object' || Array.isArray(marks)) throw bad('marks must be an object of studentId: score');
    const students = await repo.find('students', { class: test.class }); const ids = new Set(students.map((s) => s.id));
    for (const [sid, score] of Object.entries(marks)) {
      if (!ids.has(sid)) throw bad('Some students do not belong to this class');
      if (typeof score !== 'number' || !Number.isFinite(score) || score < 0 || score > test.max) throw bad(`Marks must be between 0 and ${test.max}`);
    }
    for (const [sid, score] of Object.entries(marks)) {
      await repo.remove('marks', { testId: test.id, studentId: sid });
      await repo.insert('marks', { testId: test.id, studentId: sid, score });
    }
    return { status: 200, body: { saved: Object.keys(marks).length } };
  });

  route('GET', '/tests/:id/marks', STAFF, async ({ params }) => {
    const test = await repo.findOne('tests', { id: params.id });
    if (!test) throw missing('Test not found');
    const rows = await repo.find('marks', { testId: test.id });
    return { status: 200, body: { test, marks: Object.fromEntries(rows.map((m) => [m.studentId, m.score])) } };
  });

  route('GET', '/marksheet', ANY, async ({ user, query }) => {
    const cls = str(query.class, 20); const exam = str(query.exam, 60);
    await classAccess(user, cls);
    const tests = await repo.find('tests', { class: cls, exam });
    if (!tests.length) return { status: 200, body: { class: cls, exam, subjects: [], rows: [] } };
    const students = (await repo.find('students', { class: cls })).sort((a, b) => a.roll - b.roll);
    const marks = await repo.find('marks', { testId: { $in: tests.map((t) => t.id) } });
    const subjects = [...new Set(tests.map((t) => t.subject))];
    const rows = students.map((s) => {
      const per = {}; let total = 0; let max = 0; let subjectFail = false;
      for (const sub of subjects) {
        const ts = tests.filter((t) => t.subject === sub);
        const got = ts.reduce((a, t) => a + (marks.find((m) => m.testId === t.id && m.studentId === s.id)?.score ?? 0), 0);
        const full = ts.reduce((a, t) => a + t.max, 0);
        per[sub] = got; total += got; max += full;
        if (got < 0.33 * full) subjectFail = true;
      }
      const percent = pct(total, max); const failed = subjectFail || percent < 33;
      return { studentId: s.id, name: s.name, roll: s.roll, subjects: per, total, max, percent, result: failed ? 'FAIL' : 'PASS', division: division(percent, failed) };
    });
    rows.sort((a, b) => b.total - a.total || a.roll - b.roll);
    rows.forEach((r, i) => { r.rank = i > 0 && rows[i - 1].total === r.total ? rows[i - 1].rank : i + 1; });
    const out = user.role === 'PARENT' ? rows.filter((r) => r.studentId === user.studentId) : rows;
    return { status: 200, body: { class: cls, exam, subjects, rows: out } };
  });

  // ---------- timetable ----------
  route('POST', '/timetable', ADMIN, async ({ body }) => {
    const cls = await requireClass(body?.class); const subject = str(body?.subject, 40);
    if (!DAYS.includes(body?.day)) throw bad('Day must be Mon to Sat');
    if (!Number.isInteger(body?.period) || body.period < 1 || body.period > 8) throw bad('Period must be 1 to 8');
    if (!subject) throw bad('Subject is required');
    const teacher = await repo.findOne('users', { id: str(body?.teacherId, 20), role: 'TEACHER' });
    if (!teacher) throw bad('Unknown teacher');
    if (await repo.findOne('timetable', { class: cls, day: body.day, period: body.period })) throw clash('This class already has a period at that time');
    if (await repo.findOne('timetable', { teacherId: teacher.id, day: body.day, period: body.period })) throw clash(`${teacher.name} already has a class at that time`);
    const period = { id: randomUUID(), class: cls, day: body.day, period: body.period, subject, teacherId: teacher.id, teacherName: teacher.name };
    await repo.insert('timetable', period);
    return { status: 201, body: { period } };
  });

  route('GET', '/timetable', ANY, async ({ user, query }) => {
    const f = {};
    if (user.role === 'PARENT') { f.class = (await repo.findOne('students', { id: user.studentId })).class; }
    else { if (query.class) f.class = str(query.class, 20); if (query.teacherId) f.teacherId = str(query.teacherId, 20); }
    const periods = await repo.find('timetable', f);
    periods.sort((a, b) => DAYS.indexOf(a.day) - DAYS.indexOf(b.day) || a.period - b.period);
    return { status: 200, body: { periods } };
  });

  route('DELETE', '/timetable/:id', ADMIN, async ({ params }) => {
    if (!(await repo.remove('timetable', { id: params.id }))) throw missing('Period not found');
    return { status: 200, body: {} };
  });

  // ---------- notices ----------
  route('POST', '/notices', ADMIN, async ({ user, body }) => {
    const title = str(body?.title, 120); const text = str(body?.body, 2000); const audience = str(body?.audience, 30);
    if (!title) throw bad('Title is required');
    if (!text) throw bad('Message is required');
    const okAud = ['ALL', 'TEACHERS', 'PARENTS'].includes(audience) || (audience.startsWith('CLASS:') && (await classExists(audience.slice(6))));
    if (!okAud) throw bad('Audience must be ALL, TEACHERS, PARENTS or CLASS:<name>');
    const notice = await withSeq('notice', { id: randomUUID(), title, body: text, audience, createdAt: now(), by: user.id, byName: user.name });
    await repo.insert('notices', notice);
    return { status: 201, body: { notice } };
  });

  route('GET', '/notices', ANY, async ({ user }) => {
    let all = await repo.find('notices', {});
    if (user.role === 'TEACHER') {
      const t = await repo.findOne('teachers', { id: user.id }); const mine = new Set(t?.classes || []);
      all = all.filter((n) => n.audience === 'ALL' || n.audience === 'TEACHERS' || (n.audience.startsWith('CLASS:') && mine.has(n.audience.slice(6))));
    } else if (user.role === 'PARENT') {
      const s = await repo.findOne('students', { id: user.studentId });
      all = all.filter((n) => n.audience === 'ALL' || n.audience === 'PARENTS' || n.audience === `CLASS:${s.class}`);
    }
    all.sort((a, b) => b.seq - a.seq);
    return { status: 200, body: { notices: all } };
  });

  // ---------- messages ----------
  const pairKey = (a, b) => [a, b].sort().join('|');
  route('POST', '/messages', ANY, async ({ user, body }) => {
    const text = str(body?.text, 1000); const to = str(body?.to, 60);
    const target = await repo.findOne('users', { id: to });
    if (!target || target.id === user.id) throw missing('Recipient not found');
    if (!text) throw bad('Message cannot be empty');
    if (user.role === 'PARENT' && target.role === 'PARENT') throw forbid('Parents can message school staff only');
    const msg = await withSeq('message', { id: randomUUID(), pair: pairKey(user.id, to), from: user.id, to, text, at: now(), read: false });
    await repo.insert('messages', msg);
    return { status: 201, body: { message: msg } };
  });

  route('GET', '/messages/threads', ANY, async ({ user }) => {
    const mine = [...(await repo.find('messages', { from: user.id })), ...(await repo.find('messages', { to: user.id }))];
    const groups = new Map();
    for (const m of mine) { const other = m.from === user.id ? m.to : m.from; (groups.get(other) || groups.set(other, []).get(other)).push(m); }
    const threads = [];
    for (const [otherId, msgs] of groups) {
      msgs.sort((a, b) => a.seq - b.seq);
      const u = await repo.findOne('users', { id: otherId });
      threads.push({ with: { id: otherId, name: u?.name, role: u?.role }, last: msgs[msgs.length - 1], unread: msgs.filter((m) => m.to === user.id && !m.read).length });
    }
    threads.sort((a, b) => b.last.seq - a.last.seq);
    return { status: 200, body: { threads } };
  });

  route('GET', '/messages/thread/:userId', ANY, async ({ user, params }) => {
    const msgs = await repo.find('messages', { pair: pairKey(user.id, params.userId) });
    msgs.sort((a, b) => a.seq - b.seq);
    await repo.update('messages', { pair: pairKey(user.id, params.userId), to: user.id, read: false }, { read: true });
    return { status: 200, body: { messages: msgs } };
  });

  // ---------- homework ----------
  route('POST', '/homework', STAFF, async ({ user, body }) => {
    const cls = await requireClass(body?.class); const subject = str(body?.subject, 40); const text = str(body?.text, 1000);
    if (!subject || !text) throw bad('Subject and homework text are required');
    if (!isDate(body?.due)) throw bad('Due date must look like 2026-12-23');
    const hw = await withSeq('homework', { id: randomUUID(), class: cls, subject, text, due: body.due, by: user.id, at: now() });
    await repo.insert('homework', hw);
    return { status: 201, body: { homework: hw } };
  });

  route('GET', '/homework', ANY, async ({ user, query }) => {
    let cls = str(query.class, 20);
    if (user.role === 'PARENT') cls = (await repo.findOne('students', { id: user.studentId })).class;
    const list = await repo.find('homework', cls ? { class: cls } : {});
    list.sort((a, b) => b.seq - a.seq);
    return { status: 200, body: { homework: list } };
  });

  // ---------- teacher leave ----------
  route('POST', '/leaves', ['TEACHER'], async ({ user, body }) => {
    const reason = str(body?.reason, 300);
    if (!isDate(body?.from) || !isDate(body?.to) || body.from > body.to) throw bad('Dates are not valid');
    if (!reason) throw bad('Reason is required');
    const leave = await withSeq('leave', { id: randomUUID(), teacherId: user.id, teacherName: user.name, from: body.from, to: body.to, reason, status: 'PENDING', at: now() });
    await repo.insert('leaves', leave);
    return { status: 201, body: { leave } };
  });
  route('GET', '/leaves', STAFF, async ({ user }) => {
    const leaves = await repo.find('leaves', user.role === 'TEACHER' ? { teacherId: user.id } : {});
    leaves.sort((a, b) => b.seq - a.seq);
    return { status: 200, body: { leaves } };
  });
  route('POST', '/leaves/:id/decision', ['PRINCIPAL'], async ({ user, params, body }) => {
    const leave = await repo.findOne('leaves', { id: params.id });
    if (!leave) throw missing('Leave not found');
    if (!['APPROVED', 'REJECTED'].includes(body?.status)) throw bad('Status must be APPROVED or REJECTED');
    if (leave.status !== 'PENDING') throw clash('This leave is already decided');
    await repo.update('leaves', { id: leave.id }, { status: body.status, decidedBy: user.id });
    return { status: 200, body: { leave: { ...leave, status: body.status } } };
  });

  // ---------- directory ----------
  route('GET', '/teachers', STAFF, async () => {
    const list = (await repo.find('teachers', {})).map((t) => ({ id: t.id, name: t.name, subject: t.subject, classes: t.classes }));
    list.sort((a, b) => a.id.localeCompare(b.id));
    return { status: 200, body: { teachers: list } };
  });

  route('GET', '/contacts', ANY, async ({ user, query }) => {
    const q = str(query.q, 60).toLowerCase();
    let users = await repo.find('users', {});
    users = users.filter((u) => u.id !== user.id && (user.role !== 'PARENT' || u.role !== 'PARENT'));
    if (q) users = users.filter((u) => u.id.toLowerCase().includes(q) || u.name.toLowerCase().includes(q));
    const order = { PRINCIPAL: 0, OFFICE: 1, TEACHER: 2, PARENT: 3 };
    users.sort((a, b) => order[a.role] - order[b.role] || a.id.localeCompare(b.id));
    return { status: 200, body: { contacts: users.slice(0, 50).map((u) => ({ id: u.id, name: u.name, role: u.role })) } };
  });

  // ---------- dashboard ----------
  route('GET', '/dashboard', ADMIN, async () => {
    const [students, teachers, classes, recs, fees, notices] = await Promise.all([
      repo.count('students', {}), repo.count('users', { role: 'TEACHER' }), repo.count('classes', {}),
      repo.find('attendance', { date: today() }), repo.find('fees', {}), repo.count('notices', {}),
    ]);
    const present = recs.reduce((a, r) => a + r.presentCount, 0); const absent = recs.reduce((a, r) => a + r.absentCount, 0);
    const t = feeTotals(fees);
    return { status: 200, body: {
      students, teachers, notices,
      attendanceToday: { present, absent, percent: pct(present, present + absent), recordedClasses: recs.length, totalClasses: classes },
      fees: { collected: t.paid, due: t.due, upcoming: t.upcoming },
    } };
  });

  // ---------- dispatcher ----------
  async function handle(req) {
    try {
      const method = (req.method || 'GET').toUpperCase(); const path = (req.path || '/').replace(/\/+$/, '') || '/';
      let hit = null; let params = {};
      for (const r of routes) {
        if (r.method !== method) continue;
        const m = r.rx.exec(path); if (!m) continue;
        hit = r; r.keys.forEach((k, i) => { params[k] = decodeURIComponent(m[i + 1]); }); break;
      }
      if (!hit) throw missing('Route not found');
      let user = null;
      if (hit.roles) {
        const auth = req.headers?.authorization || '';
        const claims = auth.startsWith('Bearer ') ? verifyToken(auth.slice(7), secret, now()) : null;
        if (!claims) throw new HttpError(401, 'Please sign in again');
        user = await repo.findOne('users', { id: claims.sub });
        if (!user) throw new HttpError(401, 'Please sign in again');
        if (!hit.roles.includes(user.role)) throw forbid();
      }
      const out = await hit.fn({ user, params, query: req.query || {}, body: req.body, ip: req.ip || 'unknown' });
      return { status: out.status, body: { ok: true, ...out.body } };
    } catch (e) {
      if (e instanceof HttpError) return { status: e.status, body: { ok: false, error: e.message } };
      console.error('Unhandled error:', e);
      return { status: 500, body: { ok: false, error: 'Something went wrong on our side' } };
    }
  }
  return { handle };
}
