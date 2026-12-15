// Firestore & Storage Security Rules Tests (for Firebase Emulator Suite).
// Run with: firebase emulators:exec --only firestore,storage "node firebase/tests/rules.test.mjs"
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';

const projectId = 'regain-ai-rules-test';

const testEnv = await initializeTestEnvironment({
  projectId,
  firestore: {
    rules: fs.readFileSync('firestore.rules', 'utf8'),
  },
  storage: {
    rules: fs.readFileSync('storage.rules', 'utf8'),
  },
});

try {
  const alice = testEnv.authenticatedContext('alice');
  const bob = testEnv.authenticatedContext('bob');
  const unauth = testEnv.unauthenticatedContext();

  // Unauthenticated reads/writes are denied
  await assertFails(unauth.firestore().doc('users/alice').get());
  await assertFails(
    unauth.firestore().doc('users/alice/resumes/r1').set({ uid: 'alice' }),
  );

  // Owner can write valid user profile
  await assertSucceeds(
    alice.firestore().doc('users/alice').set({
      uid: 'alice',
      dailyStudyMinutes: 60,
    }),
  );

  // Another user cannot read or write Alice's profile or subcollections
  await assertFails(bob.firestore().doc('users/alice').get());
  await assertFails(
    bob.firestore().doc('users/alice/studyPlans/p1').set({
      uid: 'alice',
      durationDays: 60,
      tasks: [],
    }),
  );

  // Invalid readinessScore (> 100) is rejected by Firestore rules
  await assertFails(
    alice.firestore().doc('users/alice/careerProgress/current').set({
      uid: 'alice',
      readinessScore: 150,
    }),
  );

  // Valid readinessScore (0..100) is accepted
  await assertSucceeds(
    alice.firestore().doc('users/alice/careerProgress/current').set({
      uid: 'alice',
      readinessScore: 64,
    }),
  );

  console.log('All Firestore security rule tests passed.');
} finally {
  await testEnv.cleanup();
}
