export const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
export const ROLES = ['PRINCIPAL', 'OFFICE', 'TEACHER', 'PARENT'];
const IST_MIN = 330;

export function todayStr(nowMs, offsetMin = IST_MIN) {
  return new Date(nowMs + offsetMin * 60_000).toISOString().slice(0, 10);
}
export function isDate(s) {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(s + 'T00:00:00Z');
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}
export function sessionMonths(nowMs) {
  const t = todayStr(nowMs); const y = Number(t.slice(0, 4)); const m = Number(t.slice(5, 7));
  const start = m >= 4 ? y : y - 1;
  const out = [];
  for (let i = 0; i < 12; i++) { const mm = ((3 + i) % 12) + 1; const yy = mm >= 4 ? start : start + 1; out.push(`${yy}-${String(mm).padStart(2, '0')}`); }
  return out;
}
export const classNumber = (c) => parseInt(String(c), 10) || 1;
export const feeAmount = (c) => 800 + 100 * classNumber(c);

// pastStatus: what months before this one are marked ('PAID' for seed history, 'NA' for a new admission)
export function buildFees(student, nowMs, { pastStatus = 'NA', currentStatus = 'DUE', newId }) {
  const cur = todayStr(nowMs).slice(0, 7);
  return sessionMonths(nowMs).map((month) => ({
    id: newId(), studentId: student.id, class: student.class, month, amount: feeAmount(student.class),
    status: month < cur ? pastStatus : month === cur ? currentStatus : 'UPCOMING', paidOn: null, receiptNo: null,
  }));
}
export function division(percent, failed) {
  if (failed) return 'Fail';
  return percent >= 60 ? 'First' : percent >= 45 ? 'Second' : 'Third';
}
export const publicUser = (u) => { const { hash, ...rest } = u; return rest; };
