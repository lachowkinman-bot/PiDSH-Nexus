// 轻量 Markdown 渲染（dev11）：开发规范窗口在浏览器中直接阅读。
// 覆盖标题 / 段落 / 列表 / 表格 / 围栏代码块 / 引用 / 行内强调与链接；零依赖、输出可预期。
const ESCAPE = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };

export function escapeHtml(text) {
  return String(text).replace(/[&<>"]/g, (ch) => ESCAPE[ch]);
}

function inline(text) {
  return escapeHtml(text)
    .replace(/`([^`]+)`/g, '<code>$1</code>')
    .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    .replace(/(^|[^*])\*([^*\n]+)\*/g, '$1<em>$2</em>')
    .replace(/\[([^\]]+)\]\(([^)]+)\)/g, '<a href="$2" target="_blank" rel="noreferrer">$1</a>');
}

export function renderMarkdownLite(markdown) {
  const lines = String(markdown || '').replace(/\r\n?/g, '\n').split('\n');
  const out = [];
  let index = 0;
  let paragraph = [];
  const flush = () => {
    if (paragraph.length) {
      out.push(`<p>${inline(paragraph.join(' '))}</p>`);
      paragraph = [];
    }
  };
  while (index < lines.length) {
    const line = lines[index];
    if (/^```/.test(line)) {
      flush();
      const code = [];
      index += 1;
      while (index < lines.length && !/^```\s*$/.test(lines[index])) {
        code.push(lines[index]);
        index += 1;
      }
      index += 1;
      out.push(`<pre class="code"><code>${escapeHtml(code.join('\n'))}</code></pre>`);
      continue;
    }
    const heading = line.match(/^(#{1,6})\s+(.*)$/);
    if (heading) {
      flush();
      const level = Math.min(heading[1].length + 1, 6); // 页面自身使用 h1，文档 h1 降为 h2
      out.push(`<h${level}>${inline(heading[2].trim())}</h${level}>`);
      index += 1;
      continue;
    }
    if (/^\s*(---|\*\*\*)\s*$/.test(line)) {
      flush();
      out.push('<hr/>');
      index += 1;
      continue;
    }
    if (/^>\s?/.test(line)) {
      flush();
      const quote = [];
      while (index < lines.length && /^>\s?/.test(lines[index])) {
        quote.push(lines[index].replace(/^>\s?/, ''));
        index += 1;
      }
      out.push(`<blockquote>${inline(quote.join(' '))}</blockquote>`);
      continue;
    }
    if (line.includes('|') && lines[index + 1] && /^\s*\|?[\s:-]+\|[\s:|-]*$/.test(lines[index + 1])) {
      flush();
      const parseRow = (row) => row.replace(/^\s*\|/, '').replace(/\|\s*$/, '').split('|').map((cell) => cell.trim());
      const header = parseRow(line);
      index += 2;
      const rows = [];
      while (index < lines.length && lines[index].includes('|') && lines[index].trim() !== '') {
        rows.push(parseRow(lines[index]));
        index += 1;
      }
      out.push(
        `<table><thead><tr>${header.map((cell) => `<th>${inline(cell)}</th>`).join('')}</tr></thead>`
        + `<tbody>${rows.map((row) => `<tr>${row.map((cell) => `<td>${inline(cell)}</td>`).join('')}</tr>`).join('')}</tbody></table>`,
      );
      continue;
    }
    const item = line.match(/^\s*(?:[-*]|\d+\.)\s+(.*)$/);
    if (item) {
      flush();
      const ordered = /^\s*\d+\./.test(line);
      const items = [];
      while (index < lines.length) {
        const match = lines[index].match(/^\s*(?:[-*]|\d+\.)\s+(.*)$/);
        if (!match) break;
        items.push(`<li>${inline(match[1])}</li>`);
        index += 1;
      }
      out.push(ordered ? `<ol>${items.join('')}</ol>` : `<ul>${items.join('')}</ul>`);
      continue;
    }
    if (line.trim() === '') {
      flush();
      index += 1;
      continue;
    }
    paragraph.push(line.trim());
    index += 1;
  }
  flush();
  return out.join('\n');
}

export function guideHtml(markdown, title = 'PiDSH Nexus · 定制工作台开发规范') {
  return `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1"/>
<title>${escapeHtml(title)}</title>
<style>
:root { color-scheme: light; }
body { margin: 0; background: #f4f6f8; color: #172033; font: 14px/1.75 system-ui, -apple-system, 'Segoe UI', 'Microsoft YaHei', sans-serif; }
.page { max-width: 920px; margin: 0 auto; padding: 28px 28px 80px; }
.doc { background: #fff; border: 1px solid #e4e7ec; border-radius: 8px; padding: 28px 34px; box-shadow: 0 1px 3px rgba(16,24,40,.06); }
h1 { font-size: 22px; margin: 0 0 6px; }
h2 { font-size: 17px; margin: 26px 0 8px; padding-top: 14px; border-top: 1px solid #f2f4f7; }
h3 { font-size: 14.5px; margin: 20px 0 6px; color: #344054; }
p { margin: 8px 0; color: #344054; }
a { color: #1458d4; }
code { background: #f2f4f7; padding: 1px 5px; border-radius: 4px; font-size: 12.5px; }
pre.code { background: #0b1220; color: #d9e2f1; border-radius: 8px; padding: 14px 16px; overflow: auto; font-size: 12.5px; line-height: 1.6; }
pre.code code { background: none; color: inherit; padding: 0; }
blockquote { margin: 10px 0; padding: 8px 14px; border-left: 3px solid #b2ccff; background: #f8fafc; color: #475467; border-radius: 0 6px 6px 0; }
table { border-collapse: collapse; width: 100%; margin: 10px 0; font-size: 12.5px; }
th, td { border: 1px solid #e4e7ec; padding: 6px 10px; text-align: left; vertical-align: top; }
th { background: #f8fafc; color: #344054; font-weight: 600; }
hr { border: none; border-top: 1px solid #e4e7ec; margin: 22px 0; }
ul, ol { margin: 8px 0; padding-left: 22px; color: #344054; }
li { margin: 3px 0; }
.meta { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; flex-wrap: wrap; }
</style>
</head>
<body>
<div class="page">
<div class="doc">
<div class="meta"><h1>${escapeHtml(title)}</h1></div>
<p style="color:#667085;font-size:12.5px">本页由应用内置渲染（来源 <code>docs/custom-workbench-standard.zh.md</code>；原始 Markdown 使用 <code>?format=markdown</code> 获取）。</p>
${renderMarkdownLite(markdown)}
</div>
</div>
</body>
</html>`;
}
