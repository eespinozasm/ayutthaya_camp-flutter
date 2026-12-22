/**
 * Tests de receivesOwnerAlerts: qué admins reciben las push de nuevos
 * usuarios y comprobantes de pago (solo los dueños, no los coaches).
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import {receivesOwnerAlerts} from "./adminNotifications";

test("los admins que ven todas las clases reciben alertas de dueño", () => {
  assert.equal(receivesOwnerAlerts({classVisibility: "all"}), true);
  // Sin el campo: comportamiento histórico, recibe todo.
  assert.equal(receivesOwnerAlerts({}), true);
  assert.equal(receivesOwnerAlerts(undefined), true);
});

test("los coaches (classVisibility own) no reciben pagos ni registros", () => {
  assert.equal(receivesOwnerAlerts({classVisibility: "own"}), false);
});
