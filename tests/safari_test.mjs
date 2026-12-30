import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import test from "node:test";
import {createContext, runInContext} from "node:vm";

function event() {
  return {addListener(listener) { this.fire = listener; }};
}

test("Mobile Safari keeps the device viewport when updating the address table", () => {
  const viewport = {setAttribute: assert.fail};
  const storage = {get: async () => ({}), onChanged: event()};
  const popup = createContext({
    chrome: {
      runtime: {getManifest: () => ({background: {}})},
      storage: {local: storage, sync: storage},
    },
    navigator: {userAgent: "Version/18.4 Mobile/15E148 Safari/604.1"},
    window: {location: {hash: "#1"}, matchMedia: () => ({addEventListener() {}})},
    document: {querySelector: selector => selector === "table" ? {offsetWidth: 600} : viewport},
  });
  for (const script of ["iputil.js", "common.js", "popup.js"]) {
    const source = new URL("../src/" + script, import.meta.url);
    runInContext(readFileSync(source, "utf8"), popup, {filename: script});
  }
  popup.zoomHack();
});

test("Safari reports the address and clears the highlight when a request finishes during lookup", async () => {
  const source = new URL("../src/", import.meta.url);
  const read = path => readFileSync(new URL(path, source), "utf8");
  const manifest = JSON.parse(read("manifest/safari-manifest.json"));
  const lookup = Promise.withResolvers();
  const started = Promise.withResolvers();
  const storage = {get: async () => ({}), set() {}, remove() {}, onChanged: event()};
  const runtime = {
    getManifest: () => manifest,
    onConnect: event(), onInstalled: event(), onMessage: event(),
    sendNativeMessage(app, message) {
      started.resolve(message);
      return lookup.promise;
    },
  };
  const webRequest = {
    onBeforeRequest: event(), onBeforeRedirect: event(), onResponseStarted: event(),
    onCompleted: event(), onErrorOccurred: event(),
  };
  const chrome = {
    runtime, webRequest,
    storage: {local: storage, sync: storage, session: storage},
    tabs: {
      query: async () => [], onCreated: event(), onRemoved: event(),
      onReplaced: event(), onUpdated: event(),
    },
    webNavigation: {onBeforeNavigate: event(), onCommitted: event()},
  };
  const timers = new Map();
  const context = createContext({
    URL, chrome, browser: chrome, navigator: {userAgent: "Version/26.0 Safari/605.1.15"},
    console: {error: assert.fail, warn: assert.fail, log() {}},
    setTimeout(callback, delay) { timers.set(delay, callback); },
  });
  for (const script of manifest.background.scripts) {
    runInContext(read(script), context, {filename: script});
  }

  const updates = [];
  await runtime.onConnect.fire({
    name: "1", onDisconnect: event(),
    postMessage(message) {
      if (message.cmd === "pushOne") updates.push(message.tuple);
    },
  });
  const request = {
    tabId: 1, requestId: "42", type: "main_frame",
    url: "https://example.com/", statusLine: "OK",
  };
  await webRequest.onBeforeRequest.fire(request);
  const response = webRequest.onResponseStarted.fire(request);
  assert.equal((await started.promise).domain, "example.com");
  const completed = webRequest.onCompleted.fire(request);
  lookup.resolve({address: "2001:db8::1", source: "dns"});
  await Promise.all([response, completed]);

  const connected = runInContext("DFLAG_CONNECTED", context);
  assert.deepEqual([...updates[0].slice(0, 3)], ["example.com", "2001:db8::1", "6"]);
  assert.ok(updates[0][3] & connected);
  timers.get(500)();
  await Promise.resolve();
  assert.equal(updates.at(-1)[3] & connected, 0);

  class Node {
    style = {};
    children = [];
    appendChild(child) { this.children.push(child); }
  }
  const popup = createContext({
    chrome, navigator: context.navigator, URL,
    window: {location: {hash: "#1"}, matchMedia: () => ({addEventListener() {}})},
    Node, document: {createElement: () => new Node(), createTextNode: text => text},
  });
  for (const script of ["iputil.js", "common.js", "popup.js"]) {
    runInContext(read(script), popup, {filename: script});
  }
  assert.equal(popup.makeHttpImg(updates[0][3]).src, "gray_lock.png");
  runInContext("gSawHttpGt1 = true", popup);
  assert.equal(popup.makeHttpImg(context.httpFlags(true, "")).src, "gray_lock.png");
  assert.equal(popup.makeHttpImg(context.httpFlags(true, "HTTP/2 200")).src, "gray_h2.png");
  assert.equal(popup.makeHttpImg(context.httpFlags(false, "OK")).src, "gray_unlock.png");

  const label = () => popup.makeRow(true, updates.at(-1)).children[2].children.join("");
  assert.equal(label(), "DNS estimate");
  async function loadImage(requestId, address, source) {
    runtime.sendNativeMessage = async () => ({address, source});
    const image = {...request, requestId, type: "image", url: request.url + "image.png"};
    await webRequest.onBeforeRequest.fire(image);
    await webRequest.onResponseStarted.fire(image);
    await webRequest.onCompleted.fire(image);
  }
  await loadImage("43", "192.0.2.1", "observer");
  assert.equal(updates.at(-1)[1], "192.0.2.1");
  assert.equal(label(), "");
  await loadImage("44", "2001:db8::2", "dns");
  assert.equal(updates.at(-1)[1], "192.0.2.1");
  assert.equal(label(), "");
});
