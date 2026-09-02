import { SERVER_SIDE_FALLBACK_BETA } from "./constants.ts";

const ANTHROPIC_VERSION = "2023-06-01";
const BASE_ANTHROPIC_BETAS = [
  "oauth-2025-04-20",
  "claude-code-20250219",
] as const;
// Manual-budget thinking (thinking.type === "enabled": Haiku 4.5, Sonnet 4.6,
// Opus 4.6) needs this beta to interleave thinking with tool use. Adaptive
// thinking models (Opus 4.7+/Fable 5) imply interleaved thinking server-side,
// so they omit it. Headers do not participate in the prompt-cache prefix, so
// driving this per request keeps the surface re-verified at each model launch
// as small as the models that actually depend on it.
const INTERLEAVED_THINKING_BETA = "interleaved-thinking-2025-05-14";
export type NativeHeaderOptions = {
  /** Set when the payload carries a `fallbacks` array (Fable 5 refusal fallback). */
  serverSideFallback?: boolean;
  /** Set for manual-budget thinking models (`thinking.type === "enabled"`). */
  interleavedThinking?: boolean;
  /**
   * Pi's own session identifier (not a Claude Code session id; this package
   * has no access to one). Stamped as both `X-Claude-Code-Session-Id` and
   * `X-Session-Id` (matching the header name used by the `session-headers`
   * extension) so a provider proxy can group this session's native Anthropic
   * requests, which bypass Pi's `before_provider_headers` hook and therefore
   * never receive `session-headers`' own stamping. Omitted when not supplied
   * or blank.
   */
  sessionId?: string;
};

const SESSION_ID_HEADER = "X-Claude-Code-Session-Id";
const GENERIC_SESSION_ID_HEADER = "X-Session-Id";

function anthropicBeta(options: NativeHeaderOptions = {}): string {
  return [
    ...BASE_ANTHROPIC_BETAS,
    ...(options.interleavedThinking ? [INTERLEAVED_THINKING_BETA] : []),
    ...(options.serverSideFallback ? [SERVER_SIDE_FALLBACK_BETA] : []),
  ].join(",");
}

/**
 * Builds the HTTP request headers required for native Anthropic API calls
 * authenticated with a Claude Code OAuth access token.
 *
 * - Sets `Authorization: Bearer <token>`.
 * - Sets JSON content type.
 * - Sets `anthropic-version` and `anthropic-beta`.
 * - Never includes `x-api-key` (OAuth lane, not API-key billing lane).
 * - Sets `X-Claude-Code-Session-Id` and `X-Session-Id` to Pi's session id
 *   when `options.sessionId` is a non-blank string; omitted otherwise so
 *   callers that do not pass a session id see no behavior change.
 */
export function buildNativeHeaders(
  accessToken: string,
  options: NativeHeaderOptions = {},
): Record<string, string> {
  if (accessToken.trim().length === 0) {
    throw new Error("Claude Code OAuth access token is missing. Run Claude Code login.");
  }

  const sessionId = options.sessionId?.trim();

  return {
    Authorization: `Bearer ${accessToken}`,
    "Content-Type": "application/json",
    "anthropic-version": ANTHROPIC_VERSION,
    "anthropic-beta": anthropicBeta(options),
    ...(sessionId ? { [SESSION_ID_HEADER]: sessionId, [GENERIC_SESSION_ID_HEADER]: sessionId } : {}),
  };
}
