/**
 * Tests de firestore.rules sobre membresía y pagos (node:test).
 * Necesitan el emulador: npm run build && firebase emulators:exec
 *   --only firestore --project demo-ayutthaya
 *   "node --test functions/lib/functions"
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";

const PROJECT = "demo-ayutthaya";
const host = process.env.FIRESTORE_EMULATOR_HOST;
const base = `http://${host}/v1/projects/${PROJECT}/databases/(default)/documents`;

const b64 = (o: unknown) => Buffer.from(JSON.stringify(o)).toString("base64url");
/** El emulador acepta tokens sin firma. */
const as = (uid: string) => ({
  Authorization: `Bearer ${b64({alg: "none", typ: "JWT"})}.${b64({
    sub: uid, user_id: uid, aud: PROJECT,
    iss: `https://securetoken.google.com/${PROJECT}`,
    iat: 0, exp: 9999999999, auth_time: 0,
    firebase: {sign_in_provider: "password", identities: {}},
  })}.`,
});
const OWNER = {Authorization: "Bearer owner"};

type Fields = Record<string, string | number | boolean>;
const fields = (data: Fields) => ({
  fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [
    k,
    typeof v === "boolean" ? {booleanValue: v} :
      typeof v === "number" ? {integerValue: String(v)} :
        ["expirationDate", "createdAt"].includes(k) ? {timestampValue: v} : {stringValue: v},
  ])),
});

const send = (method: string, path: string, headers: object, data?: Fields) =>
  fetch(`${base}/${path}`, {
    method,
    headers: {"Content-Type": "application/json", ...headers},
    body: data && JSON.stringify(fields(data)),
  }).then((r) => r.status);

const seed = async (path: string, data: Fields) =>
  assert.equal(await send("PATCH", path, OWNER, data), 200);
const update = (path: string, headers: object, data: Fields) => {
  const mask = Object.keys(data)
    .map((k) => `updateMask.fieldPaths=${k}`).join("&");
  return send("PATCH", `${path}?${mask}`, headers, data);
};
const create = (collection: string, id: string, headers: object, data: Fields) =>
  send("POST", `${collection}?documentId=${id}`, headers, data);

test("reglas", {skip: !host && "requiere el emulador"}, async (t) => {
  const fran = as("r-fran");
  const feli = as("r-feli");
  const ana = as("r-ana");

  t.beforeEach(async () => {
    await seed("users/r-fran", {role: "admin"});
    await seed("users/r-feli", {role: "admin", classVisibility: "own"});
    await seed("users/r-ana", {
      role: "student", membershipStatus: "active", name: "Ana",
      expirationDate: "2026-12-01T00:00:00Z",
    });
    await seed("payments/r-pago", {userId: "r-ana", status: "pending"});
    await seed("config/payment_settings", {charging_enabled: false});
  });

  await t.test("nadie escribe pagos desde la app", async () => {
    for (const quien of [ana, feli, fran]) {
      assert.equal(await create("payments", `n${Math.random()}`.slice(2), quien, {
        userId: "r-ana", status: "approved",
      }), 403);
      assert.equal(
        await update("payments/r-pago", quien, {status: "approved"}), 403,
      );
    }
  });

  await t.test("cada uno lee sus pagos y los admins todos", async () => {
    assert.equal(await send("GET", "payments/r-pago", ana), 200);
    assert.equal(await send("GET", "payments/r-pago", fran), 200);
    assert.equal(await send("GET", "payments/r-pago", as("r-otro")), 403);
  });

  await t.test("nadie se activa ni extiende un plan a mano", async () => {
    for (const quien of [ana, feli, fran]) {
      for (const cambio of [
        {membershipStatus: "active"},
        {expirationDate: "2030-01-01T00:00:00Z"},
        {classesPerMonth: 99},
        {planName: "Plan Peleador"},
      ] as Fields[]) {
        await seed("users/r-ana", {role: "student", membershipStatus: "none"});
        assert.equal(await update("users/r-ana", quien, cambio), 403);
      }
    }
  });

  await t.test("un coach no puede volverse dueño", async () => {
    assert.equal(
      await update("users/r-feli", feli, {classVisibility: "all"}), 403,
    );
  });

  await t.test("nadie crea de nuevo un perfil encima del que existe", async () => {
    const nuevo = {role: "student", membershipStatus: "active", createdAt: "x"};
    await seed("users/r-ana", {
      role: "student", membershipStatus: "active", photoUrl: "foto",
      createdAt: "2026-01-01T00:00:00Z",
    });
    assert.equal(await send("PATCH", "users/r-ana", ana, {
      ...nuevo, createdAt: new Date().toISOString(),
    }), 403);
    // A un admin tampoco: perdería hasta el rol.
    await seed("users/r-fran", {
      role: "admin", createdAt: "2026-01-01T00:00:00Z",
    });
    assert.equal(await send("PATCH", "users/r-fran", fran, {
      ...nuevo, createdAt: new Date().toISOString(),
    }), 403);
    // Al registrarse sí se escribe dos veces seguidas.
    await seed("users/r-ana", {
      role: "student", membershipStatus: "active",
      createdAt: new Date(Date.now() - 60000).toISOString(),
    });
    assert.equal(await send("PATCH", "users/r-ana", ana, {
      ...nuevo, createdAt: new Date().toISOString(),
    }), 200);
  });

  await t.test("lo que la app sí hace sigue funcionando", async () => {
    assert.equal(await update("users/r-ana", ana, {name: "Ana María"}), 200);
    assert.equal(await update("users/r-ana", ana, {fcmToken: "x"}), 200);
    assert.equal(
      await update("users/r-ana", ana, {membershipStatus: "inactive"}), 200,
    );
    assert.equal(await update("users/r-fran", fran, {fcmToken: "x"}), 200);
  });

  await t.test("registro: con cobros activos nace sin membresía", async () => {
    const alta = (id: string, estado: string) => create("users", id, as(id), {
      role: "student", membershipStatus: estado,
    });
    const id = () => `r-nuevo-${Math.random().toString(36).slice(2)}`;
    assert.equal(await alta(id(), "active"), 200);
    await seed("config/payment_settings", {charging_enabled: true});
    assert.equal(await alta(id(), "active"), 403);
    assert.equal(await alta(id(), "none"), 200);
    const admin = id();
    assert.equal(
      await create("users", admin, as(admin), {role: "admin"}), 403,
    );
  });
});
