const test = require('node:test');
const assert = require('node:assert/strict');
const { renderPageCanvas } = require('../render-engine.js');

function canvasFixture() {
  const calls = [];
  const context = {
    calls, save(){}, restore(){}, fillRect(...args){calls.push(['fillRect', ...args])},
    translate(...args){calls.push(['translate', ...args])}, rotate(){}, beginPath(){}, rect(){}, clip(){},
    measureText(text){return { width: text.length * 5 }}, fillText(...args){calls.push(['fillText', ...args])},
  };
  return { width: 0, height: 0, getContext: () => context, context };
}

test('renders logical page at requested resolution and omits hidden elements', async () => {
  const prior = global.document;
  const canvas = canvasFixture();
  global.document = { createElement: () => canvas };
  try {
    const result = await renderPageCanvas({ width: 200, height: 300, background: null, items: [
      { id:'visible', type:'text', text:'نص عربي', x:10, y:20, w:100, h:40, size:12, direction:'rtl' },
      { id:'hidden', type:'text', text:'غير ظاهر', x:0, y:0, w:50, h:30, size:10, hidden:true },
    ] }, 2);
    assert.equal(result.width, 400);
    assert.equal(result.height, 600);
    assert.equal(canvas.context.calls.filter(call => call[0] === 'fillText').length, 1);
    assert.deepEqual(canvas.context.calls.find(call => call[0] === 'translate'), ['translate', 20, 40]);
  } finally { global.document = prior; }
});

test('rejects exports that exceed the rendering memory guard', async () => {
  await assert.rejects(() => renderPageCanvas({ width:10000, height:10000, items:[] }, 3), /صورة كبيرة جداً/);
});
