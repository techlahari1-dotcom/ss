import { randomUUID } from 'node:crypto';
import { hashPassword, checkPasswordPolicy } from './security.js';
import { buildFees, todayStr, DAYS } from './domain.js';

const FIRST = ['Aarav', 'Ishita', 'Rohan', 'Kavya', 'Arjun', 'Diya', 'Mohit', 'Sana', 'Vivaan', 'Anaya', 'Kabir', 'Meera', 'Yash', 'Tanvi', 'Dev', 'Riya', 'Aditya', 'Pooja', 'Nikhil', 'Sneha'];
const LAST = ['Sharma', 'Patel', 'Verma', 'Gupta', 'Nair', 'Singh', 'Kumar', 'Rizvi', 'Joshi', 'Bhatt', 'Dubey', 'Rao', 'Iyer', 'Khan', 'Mishra', 'Yadav', 'Das', 'Roy', 'Jain', 'Kulkarni'];
const SUBJECTS = ['Maths', 'Hindi', 'English', 'Science', 'SST'];
const T_NAMES = ['Anita Kulkarni', 'Vikram Rao', 'Meera Singh', 'Suresh Iyer', 'Imran Khan', 'Pooja Bose', 'Rajesh Dey', 'Sunita Mishra', 'Amit Yadav', 'Neelam Jain', 'Karan Das', 'Rekha Roy', 'Manoj Gupta', 'Seema Nair', 'Harish Patel', 'Lata Verma', 'Gaurav Joshi', 'Divya Bhatt', 'Sanjay Dubey', 'Farah Rizvi'];

export const defaultClasses = () => Array.from({ length: 10 }, (_, i) => ['A', 'B'].map((s) => `${i + 1}-${s}`)).flat();

export async function seedDemo(repo, { password, classes = defaultClasses(), studentsPerClass = 10, teachers, kdfCost = 16384, now = Date.now } = {}) {
  if (!checkPasswordPolicy(password)) throw new Error('A password with 8+ characters, a letter and a number is required for seeding');
  const hash = () => hashPassword(password, kdfCost);
  const teacherCount = teachers ?? Math.min(20, Math.max(3, classes.length));

  await repo.insertMany('classes', classes.map((name) => ({ name })));
  await repo.insert('users', { id: 'principal', name: 'Dr. R. Sharma', role: 'PRINCIPAL', hash: await hash() });
  await repo.insert('users', { id: 'office', name: 'Neha Kapoor', role: 'OFFICE', hash: await hash() });

  const teacherDocs = [];
  for (let i = 0; i < teacherCount; i++) {
    const id = `T${String(i + 1).padStart(2, '0')}`;
    const t = { id, name: T_NAMES[i % T_NAMES.length], subject: SUBJECTS[i % SUBJECTS.length], classes: [...classes] };
    teacherDocs.push(t);
    await repo.insert('teachers', t);
    await repo.insert('users', { id, name: t.name, role: 'TEACHER', subject: t.subject, hash: await hash() });
  }

  const students = []; let n = 0;
  for (const cls of classes) {
    for (let r = 1; r <= studentsPerClass; r++) {
      const s = { id: randomUUID(), admNo: `ADM-${2301 + n}`, name: `${FIRST[n % FIRST.length]} ${LAST[(n * 7 + Math.floor(n / FIRST.length)) % LAST.length]}`, class: cls, roll: r, parentName: `${FIRST[(n + 3) % FIRST.length]} ${LAST[(n * 7) % LAST.length]}`, parentPhone: String(9876500000 + n) };
      students.push(s);
      await repo.insert('students', s);
      await repo.insert('users', { id: s.admNo, name: s.parentName, role: 'PARENT', studentId: s.id, hash: await hash() });
      await repo.insertMany('fees', buildFees(s, now(), { pastStatus: 'PAID', currentStatus: n % 2 === 0 ? 'DUE' : 'PAID', newId: randomUUID }));
      n++;
    }
  }
  // paid rows get receipt numbers so history looks real
  const paid = await repo.find('fees', { status: 'PAID' });
  for (const f of paid) await repo.update('fees', { id: f.id }, { receiptNo: 1000 + (await repo.next('receipt')), paidOn: f.month + '-10' });

  return { classes, students, teachers: teacherDocs };
}


// demo timetable: rotate subjects, give each slot to a free teacher of that subject
export async function seedTimetable(repo, info) {
  const { classes, teachers: teacherDocs } = info;
  const busy = new Set(); let ci = 0;
  for (const cls of classes) {
    for (let d = 0; d < DAYS.length; d++) for (let p = 1; p <= 6; p++) {
      const subject = SUBJECTS[(d + p + ci) % SUBJECTS.length];
      const t = teacherDocs.find((x) => x.subject === subject && !busy.has(`${x.id}|${d}|${p}`));
      if (!t) continue;
      busy.add(`${t.id}|${d}|${p}`);
      await repo.insert('timetable', { id: randomUUID(), class: cls, day: DAYS[d], period: p, subject, teacherId: t.id, teacherName: t.name });
    }
    ci++;
  }
}

// optional sample activity so the demo does not look empty
export async function seedHistory(repo, info, { now = Date.now } = {}) {
  await seedTimetable(repo, info);
  const today = todayStr(now());
  const days = []; let cursor = new Date(today + 'T00:00:00Z');
  while (days.length < 12) { cursor = new Date(cursor.getTime() - 86_400_000); if (cursor.getUTCDay() !== 0) days.push(cursor.toISOString().slice(0, 10)); }
  for (const cls of info.classes) {
    const kids = info.students.filter((s) => s.class === cls);
    for (const [di, date] of days.entries()) {
      const absent = kids.filter((_, i) => (i * 7 + di * 3) % 17 === 0).map((s) => s.id);
      await repo.insert('attendance', { id: randomUUID(), class: cls, date, absent, presentCount: kids.length - absent.length, absentCount: absent.length, by: 'T01', at: now() });
    }
    for (const [si, subject] of SUBJECTS.entries()) {
      const test = { id: randomUUID(), class: cls, subject, type: 'EXAM', exam: 'Half Yearly', max: 100, date: '2026-12-05', by: 'T01' };
      await repo.insert('tests', test);
      for (const [i, s] of kids.entries()) await repo.insert('marks', { testId: test.id, studentId: s.id, score: Math.min(100, 38 + ((i * 13 + si * 9 + cls.length * 5) % 58)) });
    }
    await repo.insert('homework', { id: randomUUID(), class: cls, subject: 'Maths', text: 'Exercise 5.2, questions 1 to 8', due: today, by: 'T01', at: now(), seq: await repo.next('homework') });
  }
  const notices = [
    ['Annual Day rehearsal schedule', 'Rehearsals begin Monday at 2 PM in the main hall for classes 5 to 10.', 'ALL'],
    ['PTM on Saturday 27 Dec', 'Parent-teacher meeting from 9 AM. Report cards will be shared.', 'PARENTS'],
    ['Staff meeting Wednesday', 'All teachers to meet in the staff room at 3:30 PM.', 'TEACHERS'],
  ];
  for (const [title, body, audience] of notices) await repo.insert('notices', { id: randomUUID(), title, body, audience, createdAt: now(), by: 'principal', byName: 'Dr. R. Sharma', seq: await repo.next('notice') });
}

// Seeds demo data only when the database has no users yet. Safe to call on every start.
export async function seedIfEmpty(repo, opts = {}) {
  if (!opts.password) return { seeded: false, reason: 'no password set' };
  if (await repo.count('users', {})) return { seeded: false, reason: 'database already has users' };
  const info = await seedDemo(repo, opts);
  await seedHistory(repo, info);
  return { seeded: true, students: info.students.length };
}
