/**
 * Tests del helper de tokens multi-dispositivo (node:test).
 * Correr con: npm test (compila y ejecuta node --test lib/functions).
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import {collectTokens, deadTokensFrom} from "./fcmTokens";

test("collectTokens: sin datos devuelve vacío", () => {
  assert.deepEqual(collectTokens(undefined), []);
  assert.deepEqual(collectTokens({}), []);
  assert.deepEqual(collectTokens({fcmToken: null}), []);
});

test("collectTokens: solo legacy", () => {
  assert.deepEqual(collectTokens({fcmToken: "tokA"}), ["tokA"]);
});

test("collectTokens: une legacy y mapa sin duplicar", () => {
  const tokens = collectTokens({
    fcmToken: "tokWeb",
    fcmTokens: {
      tokWeb: {platform: "web"},
      tokIphone: {platform: "ios"},
    },
  });
  assert.deepEqual(new Set(tokens), new Set(["tokWeb", "tokIphone"]));
  assert.equal(tokens.length, 2);
});

test("collectTokens: solo mapa", () => {
  assert.deepEqual(
    collectTokens({fcmTokens: {tokX: {platform: "android"}}}),
    ["tokX"],
  );
});

test("deadTokensFrom: solo tokens con error de registro inexistente", () => {
  const dead = deadTokensFrom(
    ["tok1", "tok2", "tok3", "tok4"],
    [
      {success: true},
      {success: false, error: {code: "messaging/registration-token-not-registered"}},
      {success: false, error: {code: "messaging/internal-error"}},
      {success: false, error: {code: "messaging/invalid-registration-token"}},
    ],
  );
  assert.deepEqual(dead, ["tok2", "tok4"]);
});
