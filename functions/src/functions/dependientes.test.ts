/**
 * Tests de los perfiles dependientes (node:test). `npm test` corre la parte
 * pura; la de borrado necesita el emulador (ver rules.test.ts).
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import {borrarDependientes, resolverDestinatario} from "./dependientes";

test("resolverDestinatario: un alumno normal se queda igual", () => {
  assert.deepEqual(
    resolverDestinatario("ana", {name: "Ana", role: "student"}),
    {userId: "ana", prefijo: ""},
  );
  assert.deepEqual(resolverDestinatario("x", undefined), {userId: "x", prefijo: ""});
});

test("resolverDestinatario: un hijo va al apoderado con su nombre", () => {
  assert.deepEqual(
    resolverDestinatario("h1", {
      nombre: "Mateo", name: "Mateo Rojas", accountType: "dependent",
      guardianUid: "ana",
    }),
    {userId: "ana", forUserId: "h1", prefijo: "Mateo: "},
  );
});

test("resolverDestinatario: dependiente sin apoderado no se redirige", () => {
  assert.deepEqual(
    resolverDestinatario("h2", {name: "Sin tutor", accountType: "dependent"}),
    {userId: "h2", prefijo: ""},
  );
});

test("borrarDependientes borra hijos y sus reservas, no las del apoderado", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST && "requiere el emulador",
}, async () => {
  if (admin.apps.length === 0) {
    admin.initializeApp({projectId: process.env.GCLOUD_PROJECT});
  }
  const db = admin.firestore();
  await db.collection("users").doc("dep-ana").set({name: "Ana"});
  await db.collection("users").doc("dep-h1").set({
    name: "Mateo", accountType: "dependent", guardianUid: "dep-ana",
  });
  await db.collection("users").doc("dep-h2").set({
    name: "Ajeno", accountType: "dependent", guardianUid: "dep-otro",
  });
  await db.collection("bookings").doc("dep-b1").set({userId: "dep-h1"});
  await db.collection("bookings").doc("dep-b2").set({userId: "dep-ana"});

  assert.equal(await borrarDependientes(db, "dep-ana"), 1);
  assert.equal((await db.collection("users").doc("dep-h1").get()).exists, false);
  assert.equal((await db.collection("users").doc("dep-h2").get()).exists, true);
  assert.equal((await db.collection("bookings").doc("dep-b1").get()).exists, false);
  assert.equal((await db.collection("bookings").doc("dep-b2").get()).exists, true);
});
