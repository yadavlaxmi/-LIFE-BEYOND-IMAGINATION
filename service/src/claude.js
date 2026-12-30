import Anthropic from "@anthropic-ai/sdk";
import { zodOutputFormat } from "@anthropic-ai/sdk/helpers/zod";
import { Reply, SYSTEM, buildMessages, cleanReply } from "./dialogue.js";

export const MODEL = process.env.KS1_MODEL || "claude-opus-5-6";

// Credentials come from the environment or an `ant auth login` profile.
export function claudeProvider(client = new Anthropic({ timeout: 11_000, maxRetries: 0 })) {
  return {
    name: `Claude (${MODEL})`,
    async check() { await client.models.retrieve(MODEL); },
    async reply(req) {
      const res = await client.beta.messages.parse({
        model: MODEL,
        max_tokens: 2000,
        betas: ["server-side-fallback-2026-07-01"],
        fallbacks: "default",
        system: [{ type: "text", text: SYSTEM, cache_control: { type: "ephemeral" } }],
        messages: buildMessages(req),
        output_config: { effort: "low", format: zodOutputFormat(Reply) },
      });
      if (res.stop_reason !== "end_turn" || !res.parsed_output) throw new Error(`no usable reply: ${res.stop_reason}`);
      return cleanReply(res.parsed_output, req.context);
    },
  };
}
