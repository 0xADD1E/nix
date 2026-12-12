import {
  PI_WEB_HOST_SESSION_STATE_CAPABILITY,
  type JsonValue, type PiWebServerPluginV5, type PluginSessionStateV1, type ServerPluginPeerRequestContextV5,
} from "@jmfederico/pi-web/server-plugin-api";
import {
  extensionLabel, HOOK_SYMBOL, MAX_DISABLED, MAX_ID_LENGTH, STATE_NAMESPACE,
  type ExtensionRow, type ReloadState, type SessionSettingsView,
} from "./protocol.js";

/** Shape published by the patched session daemon (sessionExtensionFilter.ts). */
interface FilterHook {
  readonly version: 1;
  readonly namespace: string;
  list(sessionId: string): {
    readonly loadedAt: string;
    readonly extensions: readonly {
      readonly id: string; readonly path: string; readonly kind: "file" | "builtin" | "inline";
      readonly locked: boolean; readonly disabled: boolean;
      readonly tools: readonly string[]; readonly commands: readonly string[]; readonly error?: string;
    }[];
    readonly unmatched: readonly string[];
    readonly problems: readonly string[];
  } | undefined;
  reload(sessionId: string): Promise<"reloaded" | "not-running">;
}

function filterHook(): FilterHook | undefined {
  const hook: unknown = Reflect.get(globalThis, HOOK_SYMBOL);
  if (typeof hook !== "object" || hook === null) return undefined;
  if (Reflect.get(hook, "version") !== 1 || Reflect.get(hook, "namespace") !== STATE_NAMESPACE) return undefined;
  if (typeof Reflect.get(hook, "list") !== "function" || typeof Reflect.get(hook, "reload") !== "function") return undefined;
  // oxlint-disable-next-line typescript/consistent-type-assertions -- Shape checked above; same-process patch contract.
  return hook as FilterHook;
}

function record(value: JsonValue): Record<string, JsonValue> {
  if (typeof value !== "object" || value === null || Array.isArray(value)) throw new Error("Invalid request");
  // oxlint-disable-next-line typescript/consistent-type-assertions -- Narrowed JSON object.
  return value as Record<string, JsonValue>;
}

function text(value: JsonValue | undefined, name: string, max = 512): string {
  if (typeof value !== "string" || value.trim() === "" || value.length > max) throw new Error(`Invalid ${name}`);
  return value;
}

function idList(value: JsonValue | undefined): string[] {
  if (!Array.isArray(value) || value.length > MAX_DISABLED) throw new Error("Invalid extension list");
  // PI WEB's inline extensions (`<inline:…>`) are never filtered, so never store them.
  return [...new Set(value.map((id) => text(id, "extension id", MAX_ID_LENGTH)))].filter((id) => !id.startsWith("<")).sort();
}

function savedDisabled(value: JsonValue | undefined): string[] {
  if (value === undefined || typeof value !== "object" || value === null || Array.isArray(value)) return [];
  const list = Reflect.get(value, "disabledExtensions");
  return Array.isArray(list) ? list.filter((id): id is string => typeof id === "string") : [];
}

class SessionSettingsService {
  private readonly reloads = new Map<string, ReloadState>();

  constructor(private readonly states: PluginSessionStateV1, private readonly lifetime: AbortSignal) {}

  async request({ scope, operation, input, signal }: ServerPluginPeerRequestContextV5): Promise<JsonValue> {
    if (scope.kind !== "workspace") throw new Error("Session settings need a workspace");
    const data = record(input);
    const selection = { projectId: scope.project.id, workspaceId: scope.workspace.id, sessionId: text(data["sessionId"], "session id") };
    switch (operation) {
      case "get":
        return this.view(selection, signal);
      case "apply": {
        const disabled = idList(data["disabled"]);
        const revision = typeof data["revision"] === "string" ? data["revision"] : "";
        await this.states.write(selection, STATE_NAMESPACE, {
          value: { version: 1, disabledExtensions: disabled },
          // Forks and agent-spawned sessions start with the same extensions disabled.
          inherit: true,
          revision,
        }, { signal });
        this.startReload(selection.sessionId);
        return this.view(selection, signal);
      }
      case "reload":
        this.startReload(selection.sessionId);
        return this.view(selection, signal);
      default:
        throw new Error(`Unknown operation: ${operation}`);
    }
  }

  private async view(selection: { projectId: string; workspaceId: string; sessionId: string }, signal: AbortSignal): Promise<JsonValue> {
    // Reading hosts the saved session, so the snapshot below reflects a real load.
    const snapshot = await this.states.read(selection, STATE_NAMESPACE, { signal });
    const hook = filterHook();
    const loaded = hook?.list(selection.sessionId);
    const extensions: ExtensionRow[] | undefined = loaded?.extensions.map((extension) => ({
      id: extension.id,
      ...extensionLabel(extension.path),
      path: extension.path,
      kind: extension.kind,
      locked: extension.locked,
      disabled: extension.disabled,
      tools: [...extension.tools],
      commands: [...extension.commands],
      ...(extension.error === undefined ? {} : { error: extension.error }),
    }));
    const view: SessionSettingsView = {
      hookAvailable: hook !== undefined,
      revision: snapshot.revision,
      disabled: savedDisabled(snapshot.value),
      ...(loaded === undefined || extensions === undefined ? {} : {
        loadedAt: loaded.loadedAt, extensions, unmatched: [...loaded.unmatched], problems: [...loaded.problems],
      }),
      reload: this.reloads.get(selection.sessionId) ?? { state: "idle" },
    };
    return JSON.parse(JSON.stringify(view)) as JsonValue;
  }

  /** Reloads outlive the 10 s peer request bound; the panel polls `get` for the outcome. */
  private startReload(sessionId: string): void {
    const hook = filterHook();
    if (hook === undefined) {
      this.reloads.set(sessionId, { state: "failed", at: new Date().toISOString(), message: "The running PI WEB lacks the session-settings patch; restart pi-web-sessiond after updating it." });
      return;
    }
    if (this.reloads.get(sessionId)?.state === "running") return;
    this.reloads.set(sessionId, { state: "running", since: new Date().toISOString() });
    hook.reload(sessionId).then(
      (outcome) => { if (!this.lifetime.aborted) this.reloads.set(sessionId, { state: "done", at: new Date().toISOString(), outcome }); },
      (error: unknown) => {
        if (this.lifetime.aborted) return;
        this.reloads.set(sessionId, { state: "failed", at: new Date().toISOString(), message: error instanceof Error ? error.message : String(error) });
      },
    );
  }
}

export default {
  apiVersion: 5,
  name: "Session settings",
  requires: [PI_WEB_HOST_SESSION_STATE_CAPABILITY],
  activate(context) {
    let service: SessionSettingsService | undefined;
    return {
      start({ capabilities }) {
        service = new SessionSettingsService(capabilities.resolve(PI_WEB_HOST_SESSION_STATE_CAPABILITY), context.lifetimeSignal);
        if (filterHook() === undefined) {
          context.logger.warn("pi-web session-settings patch not detected; settings are saved but not applied");
        }
      },
      peer: {
        request(request) {
          if (service === undefined) throw new Error("Session settings have not started");
          return service.request(request);
        },
      },
      health() {
        return filterHook() === undefined
          ? { status: "degraded", message: "Running PI WEB lacks the session-settings patch" }
          : { status: "healthy" };
      },
      dispose() { service = undefined; },
    };
  },
} satisfies PiWebServerPluginV5;
