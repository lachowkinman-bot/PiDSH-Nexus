#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'
import { actionFailure } from '../workbench-ui-plugin/lib/index.js'

const root = process.cwd()
const authUrl = process.argv[2] || ''
const records = []
const rec = (id, pass, detail = '') => {
  records.push({ id, pass: Boolean(pass), detail: String(detail) })
  console.log(`${pass ? 'PASS' : 'FAIL'} ${id} ${detail}`)
}
const shapeOk = (value) => value && value.ok === false
  && typeof value.status === 'string'
  && typeof value.code === 'string'
  && typeof value.error === 'string'
  && typeof value.retryable === 'boolean'
  && !('stack' in value)

const cases = [
  ['rejected', new Error('参数必填：workflowId'), 'ACTION_REJECTED', false],
  ['cancelled', new Error('操作已取消'), 'ACTION_CANCELLED', false],
  ['timeout', new Error('上游超时 timeout'), 'ACTION_TIMEOUT', true],
  ['unavailable', new Error('插件不可用 unavailable'), 'ACTION_UNAVAILABLE', true],
  ['failed', new Error('未知执行器崩溃'), 'ACTION_FAILED', true],
  ['secret-redaction', new Error('token=abc123 api_key=xyz987 Bearer abc.def'), 'ACTION_FAILED', true],
]
for (const [name, error, code, retryable] of cases) {
  const result = actionFailure(error, 'qa.action')
  const pass = shapeOk(result) && result.code === code && result.retryable === retryable
    && !/abc123|xyz987|abc\.def/.test(JSON.stringify(result))
  rec(`unit.${name}`, pass, `code=${result.code} retryable=${result.retryable}`)
}

if (authUrl) {
  let cookie = ''
  let response = await fetch(authUrl, { redirect: 'manual' })
  const setCookie = response.headers.get('set-cookie') || ''
  if (setCookie) cookie = setCookie.split(';', 1)[0]
  if (response.status >= 300 && response.status < 400) {
    const location = response.headers.get('location')
    if (location) response = await fetch(new URL(location, authUrl), { headers: cookie ? { cookie } : {} })
  }
  const base = new URL(authUrl).origin
  const headers = { 'content-type': 'application/json', ...(cookie ? { cookie, origin: base } : {}) }
  const call = async (method, route, body) => {
    const result = await fetch(`${base}${route}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    })
    const text = await result.text()
    let json = null
    try { json = JSON.parse(text) } catch {}
    return { status: result.status, json, text }
  }
  const workflows = await call('GET', '/workbench/api/workflows')
  const workflow = workflows.json?.workflows?.[0]
  rec('live.workflows', workflows.status === 200 && Boolean(workflow?.workflow_id), `http=${workflows.status}`)
  if (workflow?.workflow_id) {
    const started = await call('POST', '/workbench/api/workflow-instances/start', { workflowId: workflow.workflow_id })
    const id = started.json?.id
    rec('live.start', started.status === 200 && Boolean(id), `http=${started.status}`)
    if (id) {
      const success = await call('POST', '/workbench/api/workflow-instances/actions', { id, action: 'archive' })
      rec('live.success-preserved', success.status === 200 && success.json?.status === 'archived' && !('ok' in success.json), `http=${success.status} status=${success.json?.status}`)
      for (const [name, body] of [
        ['unsupported', { id, action: 'qa_unsupported_action' }],
        ['missing', { id: 'WI-QA-MISSING', action: 'run' }],
        ['validation', { id, action: '' }],
      ]) {
        const result = await call('POST', '/workbench/api/workflow-instances/actions', body)
        const safe = result.json && shapeOk(result.json) && !/token=|Bearer\s+/i.test(result.text)
        rec(`live.${name}`, result.status === 200 && safe, `http=${result.status} code=${result.json?.code}`)
      }
    }
  }
} else {
  rec('live.optional', true, 'skipped: no authenticated URL supplied')
}

const passed = records.filter((item) => item.pass).length
const report = {
  schema: 'pids-nexus/action-response-verification/v1',
  generated_at: new Date().toISOString(),
  pass: passed === records.length,
  passed,
  total: records.length,
  records,
}
fs.mkdirSync(path.join(root, 'reports/4.0'), { recursive: true })
fs.writeFileSync(path.join(root, 'reports/4.0/action-response-verification.json'), `${JSON.stringify(report, null, 2)}\n`)
console.log(`ACTION_RESPONSE_VERIFY ${report.pass ? 'PASS' : 'FAIL'} ${passed}/${records.length}`)
if (!report.pass) process.exit(1)