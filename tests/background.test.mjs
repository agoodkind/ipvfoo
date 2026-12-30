import assert from "node:assert/strict";
import { test } from "node:test";
import { runInNewContext } from "node:vm";
import { build } from "esbuild";

function event() {
  const listeners = [];
  return {
    addListener: (listener) => listeners.push(listener),
    emit: (details) =>
      Promise.all(listeners.map((listener) => listener(details))),
  };
}

async function openTab(target) {
  const { outputFiles } = await build({
    entryPoints: ["src/background.js"],
    bundle: true,
    write: false,
    define: { "process.env.TARGET": JSON.stringify(target) },
    dropLabels: ["VERBOSE1", "VERBOSE2", "VERBOSE3", "VERBOSE4", "VERBOSE5"],
  });
  const tab = { id: 1, url: "https://example.org/" };
  const icons = [];
  const nativeReply = Promise.withResolvers();
  const storage = {
    get: async () => ({}),
    set() {},
    remove() {},
    onChanged: event(),
  };
  const webRequest = {
    onBeforeRequest: event(),
    onBeforeRedirect: event(),
    onResponseStarted: event(),
    onCompleted: event(),
    onErrorOccurred: event(),
  };
  const runtime = {
    getManifest: () => ({ name: "IPvFoo", version: "test" }),
    onMessage: event(),
    onInstalled: event(),
    onConnect: event(),
    sendNativeMessage: () => nativeReply.promise,
  };
  const chrome = {
    runtime,
    storage: { local: storage, sync: storage, session: storage },
    action: {
      setIcon: (icon) => icons.push(icon.path),
      setTitle() {},
      setPopup() {},
    },
    tabs: {
      get: async () => tab,
      query: async () => [tab],
      onCreated: event(),
      onRemoved: event(),
      onReplaced: event(),
      onUpdated: event(),
    },
    webNavigation: { onBeforeNavigate: event(), onCommitted: event() },
    webRequest,
  };
  runInNewContext(outputFiles[0].text, {
    chrome,
    browser: { runtime },
    URL,
    navigator: { userAgent: "" },
    window: { matchMedia: () => ({ matches: false }) },
    setInterval() {},
    setTimeout() {},
  });
  const request = {
    tabId: tab.id,
    type: "main_frame",
    requestId: "1",
    url: tab.url,
  };
  await webRequest.onBeforeRequest.emit(request);
  return { webRequest, request, icons, nativeReply };
}

test("Chrome keeps the current page address when it prefetches another page", async () => {
  const { webRequest, request, icons } = await openTab("chrome");
  await webRequest.onResponseStarted.emit({
    ...request,
    ip: "192.0.2.1",
    statusLine: "HTTP/2 200",
  });
  const prefetch = {
    ...request,
    requestId: "2",
    documentId: "prefetch",
    url: "https://next.example.org/",
  };
  await webRequest.onBeforeRequest.emit(prefetch);
  await webRequest.onResponseStarted.emit({
    ...prefetch,
    ip: "2001:db8::1",
    statusLine: "HTTP/2 200",
  });
  assert.equal(icons.at(-1)[16], "generated_icons/darkfg16_46.png");
});

test("Safari uses the native address when the request finishes during lookup", async () => {
  const { webRequest, request, icons, nativeReply } = await openTab("safari");
  const response = webRequest.onResponseStarted.emit(request);
  await webRequest.onCompleted.emit(request);
  nativeReply.resolve({ tcpAddress: "2001:db8::1" });
  await response;
  assert.equal(icons.at(-1)[16], "darkfg16_6.png");
});
