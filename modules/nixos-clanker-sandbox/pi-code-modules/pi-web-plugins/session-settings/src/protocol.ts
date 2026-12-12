// Wire format shared by the browser panel and the server entry.
//
// The pi-web side of this feature lives in ../../../pi-web-session-extension-filter.patch:
// it filters each session's extensions from the private session state written
// here, and publishes the in-process hook the server entry uses to list a
// session's extensions and reload it.

/** Private session-state namespace read by the patched pi-web runtime factory. */
export const STATE_NAMESPACE = "pi-code-modules.session-settings";
/** In-process hook published by the patched session daemon. */
export const HOOK_SYMBOL = Symbol.for("pi-code-modules.session-extension-filter.v1");

export const MAX_DISABLED = 256;
export const MAX_ID_LENGTH = 4096;

export interface ExtensionRow {
  readonly id: string;
  readonly label: string;
  readonly detail: string;
  readonly path: string;
  readonly kind: "file" | "builtin" | "inline";
  readonly locked: boolean;
  /** Disabled in the session's latest load. */
  readonly disabled: boolean;
  readonly tools: readonly string[];
  readonly commands: readonly string[];
  readonly error?: string;
}

export type ReloadState =
  | { readonly state: "idle" }
  | { readonly state: "running"; readonly since: string }
  | { readonly state: "done"; readonly at: string; readonly outcome: "reloaded" | "not-running" }
  | { readonly state: "failed"; readonly at: string; readonly message: string };

export interface SessionSettingsView {
  /** False when the running pi-web lacks the session-settings patch. */
  readonly hookAvailable: boolean;
  /** Session-state revision for optimistic writes; "" when never written. */
  readonly revision: string;
  /** Saved setting: ids disabled for this session. */
  readonly disabled: readonly string[];
  /** Extensions offered to the session's latest load in this daemon, if any. */
  readonly loadedAt?: string;
  readonly extensions?: readonly ExtensionRow[];
  /** Saved ids that matched nothing in the latest load. */
  readonly unmatched?: readonly string[];
  readonly problems?: readonly string[];
  readonly reload: ReloadState;
}

/** Short human label for an extension path. */
export function extensionLabel(path: string): { label: string; detail: string } {
  if (path.startsWith("builtin:")) return { label: path.slice("builtin:".length), detail: "Pi built-in" };
  if (path.startsWith("<")) {
    const name = path.replace(/^<(?:inline:)?|>$/gu, "");
    return { label: /^\d+$/u.test(name) ? `PI WEB internal #${name}` : name, detail: "PI WEB internal" };
  }
  const piPackage = /\/pi-packages\/([^/]+)\//u.exec(path);
  if (piPackage?.[1] !== undefined) return { label: piPackage[1], detail: "PI WEB bundled package" };
  const nodeModules = /.*\/node_modules\/((?:@[^/]+\/)?[^/]+)\//u.exec(path);
  if (nodeModules?.[1] !== undefined) return { label: nodeModules[1], detail: "Pi package" };
  const agent = /\/\.pi\/agent\/extensions\/([^/]+)/u.exec(path);
  if (agent?.[1] !== undefined) return { label: agent[1].replace(/\.(?:ts|js)$/u, ""), detail: "Global extension" };
  const project = /\/\.pi\/extensions\/([^/]+)/u.exec(path);
  if (project?.[1] !== undefined) return { label: project[1].replace(/\.(?:ts|js)$/u, ""), detail: "Project extension" };
  const parts = path.split("/").filter((part) => part !== "");
  const file = parts.at(-1) ?? path;
  const named = /^index\.(?:ts|js|mjs)$/u.test(file) ? parts.at(-2) ?? file : file;
  return { label: named, detail: "Extension" };
}
