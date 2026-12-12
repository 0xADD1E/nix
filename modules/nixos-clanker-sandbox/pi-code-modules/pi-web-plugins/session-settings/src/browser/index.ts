import type { PiWebPluginV5, PluginCapability, StylesheetIntegrationCapabilityV1 } from "@jmfederico/pi-web/plugin-api";
import { defineSessionSettingsPanel } from "./panel.js";

const stylesheetIntegration: PluginCapability<StylesheetIntegrationCapabilityV1, 1> = {
  pluginId: "pi-web", id: "stylesheet-integration", version: 1,
  parse(value) {
    if (typeof value !== "object" || value === null
      || typeof Reflect.get(value, "registerRoot") !== "function"
      || typeof Reflect.get(value, "createController") !== "function"
      || typeof Reflect.get(value, "subscribe") !== "function") {
      throw new Error("Stylesheet integration v1 unavailable");
    }
    // oxlint-disable-next-line typescript/consistent-type-assertions -- Public capability validated above.
    return value as StylesheetIntegrationCapabilityV1;
  },
};

export default {
  apiVersion: 5,
  name: "Session settings",
  requires: [stylesheetIntegration],
  activate({ html, svg, runtimePluginId }) {
    defineSessionSettingsPanel();
    let styles: StylesheetIntegrationCapabilityV1 | undefined;
    return {
      start({ capabilities }) { styles = capabilities.resolve(stylesheetIntegration); },
      contributions: {
        actions: [{
          id: "session-settings.open",
          title: "Open Session settings",
          description: "Enable or disable Pi extensions for the selected session",
          group: "Session",
          enabled: (context) => context.state.selectedSession !== undefined,
          run: (context) => { context.selectWorkspaceTool(`${runtimePluginId}:session-settings`); },
        }],
        workspacePanels: [{
          id: "session-settings",
          title: "Session settings",
          order: 80,
          icon: svg`
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M4 6h10"></path><path d="M18 6h2"></path><circle cx="16" cy="6" r="2"></circle>
              <path d="M4 12h4"></path><path d="M12 12h8"></path><circle cx="10" cy="12" r="2"></circle>
              <path d="M4 18h12"></path><path d="M20 18h0"></path><circle cx="18" cy="18" r="2"></circle>
            </svg>
          `,
          render: (context) => html`<pi-session-settings-panel .stylesheetIntegration=${styles} .context=${context}></pi-session-settings-panel>`,
        }],
      },
    };
  },
} satisfies PiWebPluginV5;
