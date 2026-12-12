import type { JsonObject, StylesheetIntegrationCapabilityV1, WorkspacePanelContextV5 } from "@jmfederico/pi-web/plugin-api";
import type { ExtensionRow, SessionSettingsView } from "../protocol.js";

const TAG = "pi-session-settings-panel";
const POLL_MS = 1000;
const POLL_LIMIT = 120;

type Load =
  | { kind: "none" }
  | { kind: "loading" }
  | { kind: "error"; message: string }
  | { kind: "ready"; view: SessionSettingsView };

export function defineSessionSettingsPanel(): void {
  if (customElements.get(TAG) === undefined) customElements.define(TAG, SessionSettingsPanel);
}

function isView(value: unknown): value is SessionSettingsView {
  return typeof value === "object" && value !== null
    && typeof Reflect.get(value, "hookAvailable") === "boolean"
    && typeof Reflect.get(value, "revision") === "string"
    && Array.isArray(Reflect.get(value, "disabled"))
    && typeof Reflect.get(value, "reload") === "object";
}

function errorText(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

function escapeHtml(value: unknown): string {
  return String(value).replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}

function sameSet(a: ReadonlySet<string>, b: readonly string[]): boolean {
  return a.size === b.length && b.every((id) => a.has(id));
}

class SessionSettingsPanel extends HTMLElement {
  private readonly root: ShadowRoot;
  private readonly localStyle = document.createElement("style");
  private integration: StylesheetIntegrationCapabilityV1 | undefined;
  private releaseStyles: (() => void) | undefined;
  private contextValue: WorkspacePanelContextV5 | undefined;
  private key: string | undefined;
  private load: Load = { kind: "none" };
  /** Unsaved toggles; undefined means "follow the saved setting". */
  private draft: Set<string> | undefined;
  private busy = false;
  private notice: { kind: "info" | "error"; text: string } | undefined;
  private pollTimer: ReturnType<typeof setTimeout> | undefined;
  private polls = 0;
  private generation = 0;

  constructor() {
    super();
    this.root = this.attachShadow({ mode: "open" });
    this.localStyle.textContent = STYLES;
  }

  set stylesheetIntegration(value: StylesheetIntegrationCapabilityV1 | undefined) {
    if (value === this.integration) return;
    this.releaseStyles?.();
    this.releaseStyles = undefined;
    this.integration = value;
    if (this.isConnected) this.releaseStyles = value?.registerRoot(this.root, { sharedUi: true });
  }

  set context(value: WorkspacePanelContextV5 | undefined) {
    this.contextValue = value;
    const session = value?.state?.selectedSession;
    const key = value === undefined || session === undefined || session.pending
      ? undefined
      : `${value.machine.id}:${value.workspace.projectId}:${value.workspace.id}:${session.id}`;
    if (key === this.key) return;
    this.key = key;
    this.generation += 1;
    this.stopPolling();
    this.draft = undefined;
    this.notice = undefined;
    this.load = { kind: "none" };
    if (key !== undefined) void this.refresh();
    else this.render();
  }

  connectedCallback(): void {
    this.releaseStyles ??= this.integration?.registerRoot(this.root, { sharedUi: true });
    this.render();
  }

  disconnectedCallback(): void {
    this.releaseStyles?.();
    this.releaseStyles = undefined;
    this.stopPolling();
  }

  private sessionId(): string | undefined {
    const session = this.contextValue?.state?.selectedSession;
    return session === undefined || session.pending ? undefined : session.id;
  }

  private async call(operation: string, input: JsonObject): Promise<SessionSettingsView> {
    const peer = this.contextValue?.peer;
    if (peer?.request === undefined) throw new Error("The session-settings server entry is not active on this machine (restart pi-web-sessiond after installing it).");
    const result: unknown = await peer.request(operation, input);
    if (!isView(result)) throw new Error("Unexpected response from the session-settings server entry");
    return result;
  }

  private async refresh(): Promise<void> {
    const sessionId = this.sessionId();
    if (sessionId === undefined) return;
    const generation = this.generation;
    if (this.load.kind !== "ready") this.load = { kind: "loading" };
    this.render();
    try {
      const view = await this.call("get", { sessionId });
      if (generation !== this.generation) return;
      this.accept(view);
    } catch (error) {
      if (generation !== this.generation) return;
      this.load = { kind: "error", message: errorText(error) };
      this.render();
    }
  }

  private accept(view: SessionSettingsView): void {
    this.load = { kind: "ready", view };
    if (this.draft !== undefined && sameSet(this.draft, view.disabled)) this.draft = undefined;
    if (view.reload.state === "running") this.schedulePoll();
    else {
      this.stopPolling();
      if (view.reload.state === "failed") this.notice = { kind: "error", text: `Reload failed: ${view.reload.message}` };
      else if (view.reload.state === "done" && this.notice?.text.startsWith("Reloading")) {
        this.notice = { kind: "info", text: view.reload.outcome === "reloaded" ? "Session reloaded with the new extension set." : "Saved. The session applies it when it is next opened." };
      }
    }
    this.render();
  }

  private schedulePoll(): void {
    if (this.pollTimer !== undefined) return;
    if (this.polls >= POLL_LIMIT) {
      this.notice = { kind: "error", text: "Still reloading; use Refresh to check again." };
      return;
    }
    this.polls += 1;
    this.pollTimer = setTimeout(() => {
      this.pollTimer = undefined;
      void this.refresh();
    }, POLL_MS);
  }

  private stopPolling(): void {
    if (this.pollTimer !== undefined) clearTimeout(this.pollTimer);
    this.pollTimer = undefined;
    this.polls = 0;
  }

  private async submit(operation: "apply" | "reload"): Promise<void> {
    const sessionId = this.sessionId();
    if (sessionId === undefined || this.load.kind !== "ready" || this.busy) return;
    const generation = this.generation;
    const view = this.load.view;
    this.busy = true;
    this.notice = { kind: "info", text: operation === "apply" ? "Reloading the session with the new settings…" : "Reloading the session…" };
    this.render();
    try {
      const input: JsonObject = operation === "apply"
        ? { sessionId, revision: view.revision, disabled: [...(this.draft ?? new Set(view.disabled))].sort() }
        : { sessionId };
      const next = await this.call(operation, input);
      if (generation !== this.generation) return;
      this.draft = undefined;
      this.accept(next);
    } catch (error) {
      if (generation !== this.generation) return;
      const message = errorText(error);
      this.notice = { kind: "error", text: /changed; refresh/u.test(message) ? "The settings changed elsewhere; refreshed. Review and apply again." : message };
      await this.refresh();
    } finally {
      if (generation === this.generation) {
        this.busy = false;
        this.render();
      }
    }
  }

  private toggle(id: string, enabled: boolean): void {
    if (this.load.kind !== "ready") return;
    const draft = this.draft ?? new Set(this.load.view.disabled);
    if (enabled) draft.delete(id);
    else draft.add(id);
    this.draft = sameSet(draft, this.load.view.disabled) ? undefined : draft;
    this.render();
  }

  private render(): void {
    if (!this.isConnected) return;
    const body = this.renderBody();
    const template = document.createElement("template");
    template.innerHTML = `
      <section class="ui-toolbar">
        <strong class="ui-toolbar-title title">Session settings</strong>
        <span class="ui-toolbar-group">
          <button type="button" class="ui-button" data-action="refresh" ${this.load.kind === "loading" || this.busy ? "disabled" : ""}>Refresh</button>
        </span>
      </section>
      ${this.notice === undefined ? "" : `<div class="status ${this.notice.kind}" role="status">${escapeHtml(this.notice.text)}</div>`}
      <section class="viewer">${body}</section>`;
    this.root.replaceChildren(this.localStyle, template.content);
    this.root.querySelector('[data-action="refresh"]')?.addEventListener("click", () => { this.notice = undefined; void this.refresh(); });
    this.root.querySelector('[data-action="apply"]')?.addEventListener("click", () => { void this.submit("apply"); });
    this.root.querySelector('[data-action="reload"]')?.addEventListener("click", () => { void this.submit("reload"); });
    this.root.querySelector('[data-action="discard"]')?.addEventListener("click", () => { this.draft = undefined; this.render(); });
    for (const input of this.root.querySelectorAll<HTMLInputElement>("input[data-extension]")) {
      input.addEventListener("change", () => { this.toggle(input.dataset["extension"] ?? "", input.checked); });
    }
  }

  private renderBody(): string {
    if (this.key === undefined) return `<p class="muted">Select a session to manage its settings.</p>`;
    if (this.load.kind === "none" || this.load.kind === "loading") return `<p class="muted">Loading…</p>`;
    if (this.load.kind === "error") return `<div class="status error">${escapeHtml(this.load.message)}</div>`;
    const view = this.load.view;
    const disabled = this.draft ?? new Set(view.disabled);
    const dirty = this.draft !== undefined;
    const rows = view.extensions ?? [];
    const warnings = [
      ...(view.hookAvailable ? [] : ["The running PI WEB lacks the session-settings patch: settings are saved but not applied. Restart pi-web-sessiond after deploying the patched package."]),
      ...(view.problems ?? []),
    ];
    const stale = [...disabled].filter((id) => !rows.some((row) => row.id === id));
    return `
      <p class="muted intro">Extensions turned off here are not loaded for this session (and for forks and child sessions started from it). Changes apply by reloading the session, which needs it to be idle. Model providers are shared by the whole daemon and stay available.</p>
      ${warnings.map((warning) => `<div class="status error">${escapeHtml(warning)}</div>`).join("")}
      ${rows.length === 0
        ? `<p class="muted">No extension list for this session yet${view.hookAvailable ? "; it appears once the session has loaded in this daemon. Use Refresh." : "."}</p>`
        : `<ul class="extensions">${rows.map((row) => this.renderRow(row, disabled)).join("")}</ul>`}
      ${stale.length === 0 ? "" : `
        <h3>Disabled but not offered to this session</h3>
        <ul class="extensions">${stale.map((id) => `
          <li class="extension"><label>
            <input type="checkbox" data-extension="${escapeHtml(id)}" ${this.busy ? "disabled" : ""}>
            <span class="copy"><span class="path">${escapeHtml(id)}</span><span class="muted">Re-enable to drop it from the saved setting.</span></span>
          </label></li>`).join("")}</ul>`}
      <div class="actions">
        <button type="button" class="ui-button ui-button--primary" data-action="apply" ${!dirty || this.busy ? "disabled" : ""}>Apply and reload</button>
        <button type="button" class="ui-button" data-action="discard" ${!dirty || this.busy ? "disabled" : ""}>Discard changes</button>
        <button type="button" class="ui-button" data-action="reload" ${dirty || this.busy ? "disabled" : ""}>Reload session</button>
      </div>
      ${view.loadedAt === undefined ? "" : `<p class="muted small">Extension list from the session's load at ${escapeHtml(new Date(view.loadedAt).toLocaleString())}.</p>`}`;
  }

  private renderRow(row: ExtensionRow, disabled: ReadonlySet<string>): string {
    const off = disabled.has(row.id);
    const pending = off !== row.disabled;
    const provides = [
      ...(row.tools.length === 0 ? [] : [`tools: ${row.tools.join(", ")}`]),
      ...(row.commands.length === 0 ? [] : [`commands: /${row.commands.join(", /")}`]),
    ].join(" · ");
    return `
      <li class="extension ${off ? "off" : ""}"><label title="${escapeHtml(row.path)}">
        <input type="checkbox" data-extension="${escapeHtml(row.id)}" ${off ? "" : "checked"} ${row.locked || this.busy ? "disabled" : ""}>
        <span class="copy">
          <span><strong>${escapeHtml(row.label)}</strong> <span class="muted">${escapeHtml(row.detail)}${row.locked ? " · always on" : ""}${pending ? " · pending reload" : ""}</span></span>
          ${provides === "" ? "" : `<span class="muted small">${escapeHtml(provides)}</span>`}
          ${row.error === undefined ? "" : `<span class="error small">Failed to load: ${escapeHtml(row.error)}</span>`}
          <span class="path">${escapeHtml(row.path)}</span>
        </span>
      </label></li>`;
  }
}

const STYLES = `
  :host { display: contents; }
  .title { padding-inline: 10px; }
  .viewer { box-sizing: border-box; min-height: 0; overflow: auto; padding: 12px; display: grid; align-content: start; gap: 12px; }
  .muted { color: var(--pi-muted); }
  .small { font-size: 12px; }
  .intro { margin: 0; }
  h3 { margin: 4px 0 0; color: var(--pi-text-secondary); font-size: 13px; text-transform: uppercase; letter-spacing: 0.04em; }
  .extensions { list-style: none; margin: 0; padding: 0; display: grid; gap: 8px; }
  .extension label { display: grid; grid-template-columns: auto minmax(0, 1fr); gap: 10px; align-items: start; border: 1px solid var(--pi-border); border-radius: 10px; background: var(--pi-surface); padding: 10px 12px; cursor: pointer; }
  .extension.off label { opacity: 0.75; border-style: dashed; }
  .extension input { margin-top: 3px; }
  .copy { display: grid; gap: 4px; min-width: 0; }
  .path { color: var(--pi-muted); font: 11px var(--pi-mono, ui-monospace, SFMono-Regular, Menlo, Consolas, monospace); overflow-wrap: anywhere; }
  .error { color: var(--pi-danger); }
  .actions { display: flex; flex-wrap: wrap; gap: 8px; }
  .status { margin: 12px 12px 0; border: 1px solid var(--pi-border); border-radius: 8px; padding: 10px; }
  .viewer .status { margin: 0; }
  .status.info { border-color: var(--pi-accent-border); background: var(--pi-bg-overlay-soft); }
  .status.error { border-color: var(--pi-danger); color: var(--pi-danger); }
`;
