import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

const DEFAULT_API_KEY_ENV = 'WORKBENCH_MODEL_API_KEY';

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

function expandEnv(value) {
  if (typeof value !== 'string') return value;
  return value.replace(/%([^%]+)%/g, (_, name) => process.env[name] ?? `%${name}%`);
}

export function resolveModelConfigPath({ configPath, root = process.cwd() } = {}) {
  const explicit = configPath || process.env.WORKBENCH_MODEL_CONFIG;
  if (explicit) return path.resolve(explicit);
  return path.join(root, 'config', 'model-provider.json');
}

export function loadModelConfig({ configPath, root = process.cwd(), requireCredential = false } = {}) {
  const resolved = resolveModelConfigPath({ configPath, root });
  let raw;
  if (fs.existsSync(resolved)) {
    raw = readJson(resolved);
  } else {
    raw = {
      schemaVersion: '1.0',
      provider: process.env.WORKBENCH_MODEL_PROVIDER || 'offline',
      model: process.env.WORKBENCH_MODEL || process.env.WORKBENCH_ENGINE_MODEL || '',
      baseUrl: process.env.WORKBENCH_MODEL_BASE_URL || '',
      protocol: process.env.WORKBENCH_MODEL_PROTOCOL || '',
      apiKeyEnv: process.env.WORKBENCH_MODEL_API_KEY_ENV || DEFAULT_API_KEY_ENV,
      timeoutMs: Number(process.env.WORKBENCH_MODEL_TIMEOUT_MS || 120000),
      maxOutputTokens: Number(process.env.WORKBENCH_MODEL_MAX_OUTPUT_TOKENS || 2048),
      capabilities: {
        l0: true,
        l1: false,
        l2: false
      }
    };
  }

  const config = {
    ...raw,
    configPath: resolved,
    provider: String(raw.provider || '').trim(),
    model: String(raw.model || '').trim(),
    baseUrl: expandEnv(String(raw.baseUrl || '').trim()),
    protocol: String(raw.protocol || '').trim(),
    apiKeyEnv: String(raw.apiKeyEnv || '').trim(),
    timeoutMs: Number(raw.timeoutMs || 120000),
    maxOutputTokens: Number(raw.maxOutputTokens || 2048),
    capabilities: {
      l0: Boolean(raw.capabilities?.l0),
      l1: Boolean(raw.capabilities?.l1),
      l2: Boolean(raw.capabilities?.l2)
    },
    extraHeaders: raw.extraHeaders && typeof raw.extraHeaders === 'object' ? raw.extraHeaders : {}
  };

  if (!config.provider) throw new Error('MODEL_CONFIG_MISSING_PROVIDER');
  if (!['openai-compatible', 'dsh-native', 'offline'].includes(config.provider)) {
    throw new Error(`MODEL_CONFIG_UNSUPPORTED_PROVIDER:${config.provider}`);
  }
  if (config.provider !== 'offline' && !config.model) throw new Error('MODEL_CONFIG_MISSING_MODEL');
  if (config.provider === 'openai-compatible') {
    if (!config.baseUrl) throw new Error('MODEL_CONFIG_MISSING_BASE_URL');
    if (!config.protocol) config.protocol = 'openai-chat-completions';
  }
  if (config.provider === 'dsh-native' && !config.protocol) config.protocol = 'dsh-exec';
  if (requireCredential && config.apiKeyEnv && !process.env[config.apiKeyEnv]) {
    throw new Error(`MODEL_CREDENTIAL_MISSING:${config.apiKeyEnv}`);
  }
  return config;
}

export function publicModelConfig(config) {
  return {
    schemaVersion: config.schemaVersion || '1.0',
    provider: config.provider,
    model: config.model,
    baseUrl: config.baseUrl ? new URL(config.baseUrl).origin : '',
    protocol: config.protocol,
    apiKeyEnv: config.apiKeyEnv || '',
    timeoutMs: config.timeoutMs,
    capabilities: config.capabilities,
    configPath: config.configPath
  };
}

function endpointFor(config) {
  const base = config.baseUrl.replace(/\/+$/, '');
  if (base.endsWith('/chat/completions')) return base;
  return `${base}/chat/completions`;
}

function contentToText(content) {
  if (typeof content === 'string') return content;
  if (Array.isArray(content)) {
    return content
      .map((item) => typeof item === 'string' ? item : item?.text || '')
      .join('')
      .trim();
  }
  return '';
}

async function callOpenAiChat(config, messages, options = {}) {
  const key = config.apiKeyEnv ? process.env[config.apiKeyEnv] : '';
  const headers = {
    'content-type': 'application/json',
    ...config.extraHeaders
  };
  if (key) headers.authorization = `Bearer ${key}`;

  const body = {
    model: config.model,
    messages,
    temperature: options.temperature ?? 0,
    max_tokens: options.maxTokens ?? config.maxOutputTokens
  };
  if (options.tools) {
    body.tools = options.tools;
    if (options.toolChoice) body.tool_choice = options.toolChoice;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), config.timeoutMs);
  const started = Date.now();
  try {
    const response = await fetch(endpointFor(config), {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal: controller.signal
    });
    const text = await response.text();
    let payload;
    try {
      payload = JSON.parse(text);
    } catch {
      throw new Error(`MODEL_RESPONSE_NOT_JSON:${response.status}`);
    }
    if (!response.ok) {
      const message = payload?.error?.message || payload?.message || `HTTP_${response.status}`;
      throw new Error(`MODEL_HTTP_ERROR:${response.status}:${String(message).slice(0, 240)}`);
    }
    const choice = payload?.choices?.[0] || {};
    const message = choice.message || {};
    const output = contentToText(message.content);
    const toolCalls = Array.isArray(message.tool_calls) ? message.tool_calls : [];
    const usage = payload?.usage || {};
    return {
      output,
      toolCalls,
      finishReason: choice.finish_reason || '',
      model: payload?.model || config.model,
      usage: {
        inputTokens: Number(usage.prompt_tokens || usage.input_tokens || 0),
        outputTokens: Number(usage.completion_tokens || usage.output_tokens || 0),
        totalTokens: Number(usage.total_tokens || 0)
      },
      latencyMs: Date.now() - started
    };
  } catch (error) {
    if (error?.name === 'AbortError') throw new Error(`MODEL_TIMEOUT:${config.timeoutMs}`);
    throw error;
  } finally {
    clearTimeout(timer);
  }
}

function callDshNative(config, prompt) {
  const command = config.command || 'dsh';
  const started = Date.now();
  const result = spawnSync(command, ['exec', prompt], {
    encoding: 'utf8',
    timeout: config.timeoutMs,
    maxBuffer: 64 * 1024 * 1024,
    windowsHide: true,
    shell: process.platform === 'win32'
  });
  if (result.error) throw new Error(`DSH_SPAWN_ERROR:${result.error.message}`);
  if (result.status !== 0) throw new Error(`DSH_EXIT_${result.status}`);
  const output = String(result.stdout || '').trim();
  if (!output) throw new Error('DSH_EMPTY_OUTPUT');
  if (/Authentication Fails|invalid api key|401|403/i.test(output)) {
    throw new Error('DSH_AUTH_OR_REQUEST_FAILURE');
  }
  return {
    output,
    toolCalls: [],
    finishReason: 'dsh-exec',
    model: config.model || 'dsh-native',
    usage: {
      inputTokens: 0,
      outputTokens: 0,
      totalTokens: 0
    },
    latencyMs: Date.now() - started
  };
}

export async function runModel(config, prompt, options = {}) {
  if (!prompt || !String(prompt).trim()) throw new Error('MODEL_EMPTY_PROMPT');
  if (config.provider === 'offline') {
    return {
      ok: true,
      provider: 'offline',
      model: config.model || 'offline-deterministic',
      output: '[offline] deterministic fallback',
      toolCalls: [],
      usage: { inputTokens: 0, outputTokens: 0, totalTokens: 0 },
      latencyMs: 0,
      capabilities: { l0: false, l1: false, l2: false }
    };
  }
  if (config.provider === 'dsh-native') {
    const result = callDshNative(config, String(prompt));
    return {
      ok: true,
      provider: 'dsh-native',
      ...result,
      capabilities: { l0: true, l1: false, l2: Boolean(config.capabilities?.l2) }
    };
  }
  const messages = [
    { role: 'system', content: options.system || 'You are a deterministic workbench execution adapter. Return only the requested result.' },
    { role: 'user', content: String(prompt) }
  ];
  const result = await callOpenAiChat(config, messages, options);
  return {
    ok: true,
    provider: 'openai-compatible',
    ...result,
    capabilities: {
      l0: Boolean(result.output),
      l1: Boolean(result.output && result.model && result.usage.totalTokens > 0),
      l2: Boolean(result.toolCalls.length)
    }
  };
}

const toolName = 'workbench_probe_echo';
const toolDefinition = {
  type: 'function',
  function: {
    name: toolName,
    description: 'Return a value to prove that tool calling works.',
    parameters: {
      type: 'object',
      properties: {
        value: { type: 'string' }
      },
      required: ['value'],
      additionalProperties: false
    }
  }
};

export async function probeModel(config, options = {}) {
  const started = new Date().toISOString();
  const base = {
    schemaVersion: '1.0',
    startedAt: started,
    provider: config.provider,
    configuredModel: config.model || '',
    config: publicModelConfig(config)
  };
  try {
    const result = await runModel(config, 'Reply with exactly: WORKBENCH_MODEL_OK', {
      maxTokens: 32
    });
    const probe = {
      ...base,
      ok: true,
      actualModel: result.model || '',
      outputNonEmpty: Boolean(result.output),
      usage: result.usage,
      capabilities: {
        L0: config.provider !== 'offline' && Boolean(result.output),
        L1: Boolean(result.model && result.usage?.totalTokens > 0),
        L2: false,
        L2Verified: false
      },
      latencyMs: result.latencyMs
    };

    if (options.deepTools && config.provider === 'openai-compatible') {
      try {
        const toolResult = await callOpenAiChat(
          config,
          [
            { role: 'system', content: 'You must use the provided function.' },
            { role: 'user', content: `Call ${toolName} with value "ok".` }
          ],
          {
            maxTokens: 64,
            tools: [toolDefinition],
            toolChoice: { type: 'function', function: { name: toolName } }
          }
        );
        probe.capabilities.L2 = toolResult.toolCalls.some((call) => call?.function?.name === toolName);
        probe.capabilities.L2Verified = probe.capabilities.L2;
      } catch (error) {
        probe.capabilities.L2 = false;
        probe.capabilities.L2Verified = false;
        probe.l2Error = String(error.message || error).slice(0, 240);
      }
    }

    probe.finishedAt = new Date().toISOString();
    return probe;
  } catch (error) {
    return {
      ...base,
      ok: false,
      error: String(error.message || error).slice(0, 400),
      capabilities: { L0: false, L1: false, L2: false, L2Verified: false },
      finishedAt: new Date().toISOString()
    };
  }
}

export function writeJsonAtomic(file, value) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = `${file}.${process.pid}.${Date.now()}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(value, null, 2), 'utf8');
  fs.renameSync(tmp, file);
}

export function tempDir() {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'workbench-model-'));
}
