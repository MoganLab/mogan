'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { LoroDoc } = require('loro-crdt');
const { DocEntry } = require('../registry');

test('a rejected malformed update does not block subsequent valid updates', async () => {
  const persisted = [];
  const broadcasts = [];

  const store = {
    async readState() {
      return { snapshot: null, updates: [...persisted] };
    },
    async readMeta() {
      return { updateCount: persisted.length, snapshotSeq: 0 };
    },
    async appendUpdate(docId, payload) {
      persisted.push(Buffer.from(payload));
    }
  };

  const source = new LoroDoc();
  source.getText('content').insert(0, 'valid update');
  source.commit();

  const validPayload = Buffer.from(source.export({ mode: 'update' }));
  const entry = new DocEntry('regression-doc', store);

  const malformedUpdate = entry.applyUpdate(Buffer.from([0]), () => {});

  const validUpdate = entry.applyUpdate(validPayload, payload => {
    broadcasts.push(Buffer.from(payload));
  });

  await assert.rejects(malformedUpdate);

  await assert.doesNotReject(validUpdate);

  assert.equal(persisted.length, 1);
  assert.equal(broadcasts.length, 1);
  assert.equal(entry.seq, 1);
  assert.equal(
    entry.shadow.getText('content').toString(),
    'valid update',
    'the rejected import must not mutate the shadow document'
  );

  const state = await entry.stateForSync();

  assert.equal(state.updates.length, 1);
  assert.deepEqual(state.updates[0], validPayload);
});

test('a persistence failure keeps the queue failed', async () => {
  const persistenceError = new Error('disk write failed');
  let appendCalls = 0;
  let broadcastCalls = 0;

  const store = {
    async readState() {
      return { snapshot: null, updates: [] };
    },
    async readMeta() {
      return { updateCount: 0, snapshotSeq: 0 };
    },
    async appendUpdate() {
      appendCalls += 1;
      throw persistenceError;
    }
  };

  const source = new LoroDoc();
  source.getText('content').insert(0, 'valid update');
  source.commit();

  const validPayload = Buffer.from(source.export({ mode: 'update' }));
  const entry = new DocEntry('persistence-failure-doc', store);

  await assert.rejects(
    entry.applyUpdate(validPayload, () => {
      broadcastCalls += 1;
    }),
    /disk write failed/
  );

  await assert.rejects(
    entry.applyUpdate(validPayload, () => {
      broadcastCalls += 1;
    }),
    /disk write failed/
  );

  assert.equal(appendCalls, 1, 'later updates must not execute');
  assert.equal(broadcastCalls, 1, 'later updates must not be broadcast');
  assert.equal(entry.seq, 1, 'the failed persistence attempt must not be counted twice');

  await assert.rejects(
    entry.stateForSync(),
    /disk write failed/,
    'RESYNC must not report state as healthy after persistence failure'
  );
});
