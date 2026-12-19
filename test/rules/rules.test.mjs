// Checks firestore.rules against the local Firestore emulator, as different
// people, over its REST interface. No packages and no real project needed:
//
//   firebase emulators:exec --only firestore --project demo-siz \
//     "node --test test/rules/rules.test.mjs"
import assert from 'node:assert/strict';
import { before, test } from 'node:test';

const host = process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080';
const project = 'demo-siz';
const root = `projects/${project}/databases/(default)/documents`;
const base = `http://${host}/v1/${root}`;

// The emulator accepts unsigned tokens, which is what makes this possible.
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = (uid) =>
  `${b64({ alg: 'none', typ: 'JWT' })}.${b64({
    sub: uid,
    user_id: uid,
    aud: project,
    iss: `https://securetoken.google.com/${project}`,
    iat: 0,
    exp: 4102444800,
    firebase: { sign_in_provider: 'anonymous', identities: {} },
  })}.`;

function value(v) {
  if (v === null) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } };
  if (typeof v === 'object') return { mapValue: { fields: fields(v) } };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (Number.isInteger(v)) return { integerValue: String(v) };
  if (typeof v === 'number') return { doubleValue: v };
  return { stringValue: v };
}
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, value(v)]));

async function call(uid, url, body, method = 'POST') {
  const headers = { 'content-type': 'application/json' };
  if (uid) headers.authorization = `Bearer ${uid === 'owner' ? 'owner' : token(uid)}`;
  const r = await fetch(url, { method, headers, body: body && JSON.stringify(body) });
  const text = await r.text();
  if (r.status !== 200 && r.status !== 403) throw new Error(`${r.status} ${text}`);
  return r.status === 200;
}

const commit = (uid, ...writes) => call(uid, `${base}:commit`, { writes });
const put = (path, data) => ({ update: { name: `${root}/${path}`, fields: fields(data) } });
const drop = (path) => ({ delete: `${root}/${path}` });
// The same shape the app's update() and arrayUnion() produce.
const patch = (path, data, mask, unions = {}) => ({
  update: { name: `${root}/${path}`, fields: fields(data) },
  updateMask: { fieldPaths: mask },
  updateTransforms: Object.entries(unions).map(([fieldPath, add]) => ({
    fieldPath,
    appendMissingElements: { values: add.map(value) },
  })),
  currentDocument: { exists: true },
});
const read = (uid, path) => call(uid, `${base}/${path}`, undefined, 'GET');

const yes = async (p, why) => assert.equal(await p, true, why);
const no = async (p, why) => assert.equal(await p, false, why);

const seat = (id, uid = null, extra = {}) => ({
  id, name: id, tint: 0, upi: '', uid, headStart: 0, gone: false, ...extra,
});
const flat = (extra = {}) => ({
  id: 'f1', name: 'Shanti', enamel: 'butter', currency: 'INR',
  members: { ann: seat('ann', 'uAnn'), bo: seat('bo') },
  order: ['ann', 'bo'], memberUids: ['uAnn'], createdBy: 'uAnn', ...extra,
});
const hours = (n) => new Date(Date.now() + n * 3600e3);
const invite = (extra = {}) => ({
  flatId: 'f1', flatName: 'Shanti', openSeats: { bo: 'bo' }, createdBy: 'uAnn',
  expiresAt: hours(72), ...extra,
});
const bill = (extra = {}) => ({
  id: 'b1', title: 'Milk', amount: 5000, paidBy: 'ann', shares: { ann: 2500, bo: 2500 }, ...extra,
});
const CODE = 'K7RT4MWX';
const OLD = 'K7RT4MWA';

const takeBo = (uid, code = CODE) =>
  patch('flats/f1', { members: { bo: { uid } }, joinedWith: code, joinedAs: 'bo' },
    ['members.bo.uid', 'joinedWith', 'joinedAs'], { memberUids: [uid] });
const newSeat = (uid, id) =>
  patch('flats/f1', { members: { [id]: seat(id, uid) }, joinedWith: CODE, joinedAs: id },
    [`members.${id}`, 'joinedWith', 'joinedAs'], { order: [id], memberUids: [uid] });

before(async () => {
  const r = await fetch(`http://${host}/emulator/v1/${root}`, { method: 'DELETE' });
  assert.equal(r.status, 200);
});

test('a flat starts with exactly its maker on the guest list', async () => {
  await no(commit(null, put('flats/f1', flat())), 'signed out');
  await no(commit('uAnn', put('flats/f1', flat({ memberUids: ['uAnn', 'uEve'] }))), 'extra guest');
  await no(commit('uEve', put('flats/f1', flat())), 'in someone else\'s name');
  await yes(commit('uAnn', put('flats/f1', flat())), 'the honest way');
});

test('outsiders see and change nothing', async () => {
  await yes(read('uAnn', 'flats/f1'));
  await no(read('uEve', 'flats/f1'));
  await no(read(null, 'flats/f1'));
  await no(read('uEve', 'flats'), 'browsing flats');
  await no(commit('uEve', put('flats/f1/bills/b1', bill())));
  await no(read('uEve', 'flats/f1/bills/b1'));
  await no(commit('uEve', patch('flats/f1', { name: 'Mine' }, ['name'])));
});

test('repeats and pins have to make sense', async () => {
  const round = {
    id: 'r1', title: 'Rent', amount: 4800000, paidBy: 'ann', people: ['ann', 'bo'],
    mode: 'equal', values: {}, every: 'month', day: 1, next: '2027-01-01T00:00:00.000',
    note: '', ask: false,
  };
  const at = 'flats/f1/repeats/r1';
  await no(commit('uEve', put(at, round)), 'an outsider');
  await yes(commit('uAnn', put(at, round)));
  await no(read('uEve', at));
  await no(commit('uAnn', put(at, { ...round, every: 'minute' })), 'every minute');
  await no(commit('uAnn', put(at, { ...round, amount: -1 })), 'less than nothing');
  await no(commit('uAnn', put(at, { ...round, paidBy: 'nobody' })), 'paid by nobody');
  await yes(commit('uAnn', drop(at)));

  const note = {
    id: 'n1', kind: 'note', by: 'ann', at: '2026-12-18T10:00:00.000', text: 'Gone for milk',
    art: '', tint: 1, to: null,
  };
  const pin = 'flats/f1/pins/n1';
  await no(commit('uEve', put(pin, note)), 'an outsider');
  await yes(commit('uAnn', put(pin, note)));
  await no(read('uEve', pin));
  await no(commit('uAnn', put(pin, { ...note, text: 'x'.repeat(201) })), 'an essay');
  await no(commit('uAnn', put(pin, { ...note, kind: 'photo' })), 'photos stay on the phone');
  await no(commit('uAnn', put(pin, { ...note, photo: 'data' })), 'nothing extra');
  await yes(commit('uAnn', drop(pin)));
});

test('the door finish and what was bought', async () => {
  await yes(commit('uAnn', patch('flats/f1', { finish: 'speckled' }, ['finish'])));
  await no(commit('uAnn', patch('flats/f1', { finish: 'x'.repeat(21) }, ['finish'])));
  const milk = bill({ id: 'b9', items: ['Milk', 'Eggs'], repeatOf: null });
  await yes(commit('uAnn', put('flats/f1/bills/b9', milk)));
  await no(commit('uAnn', put('flats/f1/bills/b9', { ...milk, items: 'Milk' })));
  await yes(commit('uAnn', drop('flats/f1/bills/b9')));
});

test('bills and payments have to make sense', async () => {
  await yes(commit('uAnn', put('flats/f1/bills/b1', bill())));
  await no(commit('uAnn', put('flats/f1/bills/b1', bill({ amount: -5 }))));
  await no(commit('uAnn', put('flats/f1/bills/b1', bill({ amount: 12.5 }))));
  await no(commit('uAnn', put('flats/f1/bills/b1', bill({ paidBy: 'nobody' }))));
  const pay = { id: 'p1', from: 'bo', to: 'ann', amount: 2500, at: '2026-12-18' };
  await yes(commit('uAnn', put('flats/f1/payments/p1', pay)));
  await no(commit('uAnn', put('flats/f1/payments/p1', { ...pay, amount: 1 })), 'rewriting history');
  await no(commit('uAnn', put('flats/f1/payments/p2', { ...pay, id: 'p2', to: 'bo' })), 'paying yourself');
  await yes(commit('uAnn', drop('flats/f1/payments/p1')), 'undo');
});

test('invites are made by people inside and cannot be listed or altered', async () => {
  await no(commit('uEve', put(`invites/${CODE}`, invite({ createdBy: 'uEve' }))), 'from outside');
  await no(commit('uAnn', put(`invites/${CODE}`, invite({ expiresAt: hours(24 * 30) }))), 'too long');
  await no(commit('uAnn', put('invites/ABC', invite())), 'too short a code');
  await yes(commit('uAnn', put(`invites/${CODE}`, invite())));
  await no(commit('uAnn', put(`invites/${CODE}`, invite({ flatName: 'Other' }))), 'overwriting');
  await yes(read('uEve', `invites/${CODE}`), 'knowing the code');
  await no(read('uEve', 'invites'), 'browsing invites');
  await no(read(null, `invites/${CODE}`));
  // Only an admin can plant one that has already run out.
  await yes(commit('owner', put(`invites/${OLD}`, invite({ expiresAt: hours(-1) }))));
  await yes(commit('owner', put('invites/K7RT4MWC', invite({ flatId: 'f2' }))));
});

test('joining takes a live code for this flat, and adds only yourself', async () => {
  await no(commit('uBo', takeBo('uBo', 'ZZZZZZZZ')), 'made-up code');
  await no(commit('uBo', takeBo('uBo', OLD)), 'code that ran out');
  await no(commit('uBo', takeBo('uBo', 'K7RT4MWC')), 'code for another flat');
  await no(commit('uBo', takeBo('uEve')), 'adding someone else');
  await no(commit('uBo', patch('flats/f1',
    { members: { ann: { uid: 'uBo' } }, joinedWith: CODE, joinedAs: 'ann' },
    ['members.ann.uid', 'joinedWith', 'joinedAs'], { memberUids: ['uBo'] })), 'taking a seat with someone in it');
  await no(commit('uBo', patch('flats/f1',
    { members: { bo: seat('bo', 'uBo', { headStart: 99 }) }, joinedWith: CODE, joinedAs: 'bo' },
    ['members.bo', 'joinedWith', 'joinedAs'], { memberUids: ['uBo'] })), 'editing the seat on the way in');
  await no(commit('uBo', patch('flats/f1',
    { members: { bo: { uid: 'uBo' } }, joinedWith: CODE, joinedAs: 'bo', name: 'Bo Land' },
    ['members.bo.uid', 'joinedWith', 'joinedAs', 'name'], { memberUids: ['uBo'] })), 'renaming on the way in');
  await yes(commit('uBo', takeBo('uBo')), 'the honest way');
  await yes(read('uBo', 'flats/f1'));
  await no(commit('uCy', takeBo('uCy')), 'the seat is taken now');
  await yes(commit('uCy', newSeat('uCy', 'cy')), 'a new seat');
});

test('people inside cannot let others in by hand, but can leave', async () => {
  await no(commit('uAnn', patch('flats/f1', { memberUids: ['uAnn', 'uBo', 'uCy', 'uEve'] }, ['memberUids'])));
  await no(commit('uAnn', patch('flats/f1', { memberUids: ['uAnn', 'uBo', 'uEve'] }, ['memberUids'])), 'swapping');
  await no(commit('uAnn', drop('flats/f1')), 'deleting the flat');
  await yes(commit('uCy', patch('flats/f1',
    { members: { cy: { uid: null } }, memberUids: ['uAnn', 'uBo'] }, ['members.cy.uid', 'memberUids'])));
  await no(read('uCy', 'flats/f1'), 'after leaving');
});

test('the ninth person does not fit', async () => {
  for (let i = 3; i <= 8; i++) await yes(commit(`u${i}`, newSeat(`u${i}`, `m${i}`)), `person ${i}`);
  await no(commit('u9', newSeat('u9', 'm9')));
});

test('anything else is closed', async () => {
  await no(commit('uAnn', put('rooms/r1', { a: 1 })));
  await no(commit('uAnn', put('flats/f1/door/d1', { id: 'd1', x: 1, y: 1, tilt: 0, z: 1, script: 'x' })));
  await yes(commit('uAnn', put('flats/f1/door/d1', { id: 'd1', x: .5, y: .5, tilt: 0, z: 1 })));
});
