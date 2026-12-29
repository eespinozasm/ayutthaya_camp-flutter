/**
 * Reglas de Firestore (firestore.rules) con el emulador:
 *
 *   npm run build && firebase emulators:exec --only firestore \
 *     --project demo-reglas "node --test functions/lib/functions/rules.test.js"
 *
 * Sin emulador (FIRESTORE_EMULATOR_HOST), los tests se saltan.
 */
import {describe, test, before, after, beforeEach} from "node:test";
import * as fs from "fs";
import * as path from "path";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  updateDoc,
  where,
} from "firebase/firestore";

const skip = !process.env.FIRESTORE_EMULATOR_HOST && "requiere el emulador";

describe("firestore.rules", {skip}, () => {
  let env: RulesTestEnvironment;

  const ANA = "ana"; // apoderada
  const JUAN = "juan"; // otro alumno
  const KRU = "kru"; // admin
  const HIJO = "hijo-de-ana";

  before(async () => {
    env = await initializeTestEnvironment({
      projectId: "demo-reglas",
      firestore: {
        rules: fs.readFileSync(
          path.resolve(__dirname, "../../../firestore.rules"),
          "utf8",
        ),
      },
    });
  });

  after(async () => {
    await env?.cleanup();
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users", ANA), {
        name: "Ana Rojas", email: "ana@a.cl", role: "student",
        membershipStatus: "active",
      });
      await setDoc(doc(db, "users", JUAN), {
        name: "Juan", email: "juan@a.cl", role: "student",
        membershipStatus: "active",
      });
      await setDoc(doc(db, "users", KRU), {name: "Kru", role: "admin"});
      await setDoc(doc(db, "users", HIJO), {
        name: "Mateo Rojas", role: "student", accountType: "dependent",
        guardianUid: ANA, membershipStatus: "none", sex: "male",
      });
    });
  });

  const como = (uid: string) => env.authenticatedContext(uid).firestore();

  const hijoNuevo = (guardianUid: string, extra: Record<string, unknown> = {}) => ({
    name: "Antonia Rojas", role: "student", accountType: "dependent",
    guardianUid, membershipStatus: "none", sex: "female", ...extra,
  });

  test("users: el apoderado crea a su hijo con id generado", async () => {
    const db = como(ANA);
    await assertSucceeds(
      setDoc(doc(db, "users", "nuevo-hijo"), hijoNuevo(ANA)),
    );
  });

  test("users: no se puede crear un hijo para otro apoderado", async () => {
    const db = como(JUAN);
    await assertFails(setDoc(doc(db, "users", "nuevo-hijo"), hijoNuevo(ANA)));
  });

  test("users: un hijo no puede nacer admin ni con correo", async () => {
    const db = como(ANA);
    await assertFails(
      setDoc(doc(db, "users", "h-admin"), hijoNuevo(ANA, {role: "admin"})),
    );
    await assertFails(
      setDoc(doc(db, "users", "h-mail"), hijoNuevo(ANA, {email: "x@a.cl"})),
    );
  });

  test("users: el apoderado lee y lista a sus hijos; otro alumno no", async () => {
    await assertSucceeds(getDoc(doc(como(ANA), "users", HIJO)));
    await assertSucceeds(getDocs(query(
      collection(como(ANA), "users"), where("guardianUid", "==", ANA),
    )));
    await assertFails(getDoc(doc(como(JUAN), "users", HIJO)));
    await assertFails(getDocs(query(
      collection(como(JUAN), "users"), where("guardianUid", "==", ANA),
    )));
  });

  test("users: el apoderado edita a su hijo, pero no lo activa ni lo desvincula", async () => {
    const db = como(ANA);
    await assertSucceeds(
      updateDoc(doc(db, "users", HIJO), {name: "Mateo I. Rojas", sex: "male"}),
    );
    await assertFails(
      updateDoc(doc(db, "users", HIJO), {membershipStatus: "active"}),
    );
    await assertFails(updateDoc(doc(db, "users", HIJO), {guardianUid: JUAN}));
    await assertFails(
      updateDoc(doc(db, "users", HIJO), {accountType: "account"}),
    );
    await assertFails(updateDoc(doc(db, "users", HIJO), {role: "admin"}));
    await assertFails(updateDoc(doc(como(JUAN), "users", HIJO), {name: "X"}));
  });

  const reserva = (userId: string) => ({
    userId, userName: "Mateo", userEmail: "ana@a.cl", scheduleId: "s1",
    scheduleTime: "17:00", scheduleType: "Muay Thai Kids",
    instructor: "Francisco", classDate: new Date(), status: "confirmed",
  });

  test("bookings: el apoderado reserva, cancela y borra por su hijo", async () => {
    const db = como(ANA);
    await assertSucceeds(setDoc(doc(db, "bookings", "b1"), reserva(HIJO)));
    await assertSucceeds(
      updateDoc(doc(db, "bookings", "b1"), {status: "cancelled"}),
    );
    await assertSucceeds(deleteDoc(doc(db, "bookings", "b1")));
  });

  test("bookings: nadie más reserva por un hijo ajeno (salvo admin)", async () => {
    await assertFails(setDoc(doc(como(JUAN), "bookings", "b2"), reserva(HIJO)));
    await assertSucceeds(setDoc(doc(como(KRU), "bookings", "b3"), reserva(HIJO)));
  });

  test("payments: el apoderado registra y lee el pago de su hijo", async () => {
    const db = como(ANA);
    await assertSucceeds(setDoc(doc(db, "payments", "p1"), {
      userId: HIJO, userName: "Mateo", userEmail: "ana@a.cl", amount: 30000,
      status: "pending", type: "transfer",
    }));
    await assertSucceeds(getDoc(doc(db, "payments", "p1")));
    await assertFails(getDoc(doc(como(JUAN), "payments", "p1")));
  });

  test("regresión: el alumno sigue creando y editando solo su propio perfil", async () => {
    await assertSucceeds(setDoc(doc(como("nuevo"), "users", "nuevo"), {
      email: "n@a.cl", name: "Nuevo", role: "student", membershipStatus: "none",
    }));
    await assertFails(setDoc(doc(como("nuevo"), "users", "otro"), {
      email: "o@a.cl", name: "Otro", role: "student", membershipStatus: "none",
    }));
    await assertFails(updateDoc(doc(como(JUAN), "users", ANA), {name: "X"}));
    await assertSucceeds(updateDoc(doc(como(ANA), "users", ANA), {name: "Ana R."}));
  });
});
