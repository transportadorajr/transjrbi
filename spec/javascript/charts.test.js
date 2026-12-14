import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import Chartkick from 'chartkick';
import {
  barLabelAlign,
  barLabelColor,
  destroyChartsOnRender,
  drawGaugeNeedle,
  drawStackedLabels,
  fitsInsideBar,
  formatBarLabel,
  gaugeNeedleAngle,
  prepareStackedLabels,
  stackedLabelLines,
  stackedRowOffset,
  stacksLabels,
} from '../../app/javascript/charts';

const contextWith = (value, barLength, textWidth = 60) => ({
  chart: {
    options: {
      indexAxis: 'y',
      plugins: {
        tooltip: { callbacks: { label: ({ parsed }) => `R$ ${parsed.x.toFixed(2)}` } },
        datalabels: { font: { size: 11, weight: 600 } },
      },
    },
    ctx: { measureText: () => ({ width: textWidth }) },
    getDatasetMeta: () => ({ data: [{ getProps: () => ({ x: 20 + barLength, base: 20 }) }] }),
  },
  dataset: { data: [value], backgroundColor: '#2563eb' },
  datasetIndex: 0,
  dataIndex: 0,
});

describe('formatBarLabel', () => {
  it('formats the value like the tooltip', () => {
    expect(formatBarLabel(15000, contextWith(15000, 200))).toBe('R$ 15000.00');
  });

  it('leaves a bar without value unlabeled', () => {
    expect(formatBarLabel(0, contextWith(0, 0))).toBeNull();
  });
});

describe('fitsInsideBar', () => {
  it('fits a value in a bar long enough to hold it', () => {
    expect(fitsInsideBar(contextWith(15000, 200))).toBe(true);
  });

  it('does not fit a value in a bar too short to hold it', () => {
    expect(fitsInsideBar(contextWith(300, 40))).toBe(false);
  });

  it('measures a negative bar from its base', () => {
    expect(fitsInsideBar(contextWith(-1500, -200))).toBe(true);
  });
});

describe('barLabelAlign', () => {
  it('writes the value inside the end of a bar that holds it', () => {
    expect(barLabelAlign(contextWith(15000, 200))).toBe('start');
  });

  it('writes the value beside a short bar', () => {
    expect(barLabelAlign(contextWith(300, 40))).toBe('end');
  });
});

describe('barLabelColor', () => {
  it('writes the value in white inside the bar', () => {
    expect(barLabelColor(contextWith(15000, 200))).toBe('#ffffff');
  });

  it('writes the value beside a short bar in the color of the bar', () => {
    expect(barLabelColor(contextWith(300, 40))).toBe('#2563eb');
  });
});

describe('destroyChartsOnRender', () => {
  let destroyed;

  const beforeRender = () => {
    const rendered = [];
    const event = new CustomEvent('turbo:before-render', {
      detail: { render: (current, next) => rendered.push([current, next]) },
    });
    document.dispatchEvent(event);
    return { event, rendered };
  };

  beforeEach(() => {
    destroyed = [];
    Chartkick.charts = { 'chart-1': { destroy: () => destroyed.push('chart-1') } };
  });

  afterEach(() => {
    Chartkick.charts = {};
  });

  it('keeps the charts while turbo does not replace the page', () => {
    beforeRender();

    expect(destroyed).toEqual([]);
    expect(Object.keys(Chartkick.charts)).toEqual(['chart-1']);
  });

  it('destroys the charts right before turbo replaces the page', () => {
    const { event, rendered } = beforeRender();

    event.detail.render('current', 'next');

    expect(destroyed).toEqual(['chart-1']);
    expect(Chartkick.charts).toEqual({});
    expect(rendered).toEqual([['current', 'next']]);
  });

  it('ignores an event without a render function', () => {
    const event = { detail: {} };

    destroyChartsOnRender(event);

    expect(event.detail.render).toBeUndefined();
  });
});

describe('gaugeNeedleAngle', () => {
  it('turns the needle along the half circle in proportion to the value', () => {
    expect(gaugeNeedleAngle(0, 1.2, Math.PI)).toBe(Math.PI);
    expect(gaugeNeedleAngle(0.6, 1.2, Math.PI)).toBe(Math.PI * 1.5);
  });

  it('stops the needle at the ends of the scale', () => {
    expect(gaugeNeedleAngle(3, 1.2, Math.PI)).toBe(Math.PI * 2);
    expect(gaugeNeedleAngle(-1, 1.2, Math.PI)).toBe(Math.PI);
  });
});

describe('drawGaugeNeedle', () => {
  const gaugeChart = () => {
    const calls = [];
    const ctx = new Proxy(
      {},
      {
        get: (target, name) => (name in target ? target[name] : (...args) => calls.push([name, ...args])),
        set: (target, name, value) => {
          target[name] = value;
          return true;
        },
      }
    );
    const arc = { getProps: () => ({ x: 100, y: 100, startAngle: Math.PI, outerRadius: 50 }) };

    return { calls, chart: { ctx, getDatasetMeta: () => ({ data: [arc] }) } };
  };

  it('draws the needle from the center towards the value', () => {
    const { calls, chart } = gaugeChart();

    drawGaugeNeedle(chart, {}, { value: 0.6, max: 1.2, color: '#1a2a3a' });

    const [, x, y] = calls.find(([name]) => name === 'lineTo');
    expect(x).toBeCloseTo(100);
    expect(y).toBeCloseTo(55);
    expect(chart.ctx.strokeStyle).toBe('#1a2a3a');
  });

  it('draws nothing on a chart without a gauge value', () => {
    const { calls, chart } = gaugeChart();

    drawGaugeNeedle(chart, {}, {});

    expect(calls).toEqual([]);
  });
});

describe('stacked labels', () => {
  const LONG_ROUTE = 'SANTA ISABEL DO IVAI/PR → SAO JOSE DOS CAMPOS/SP';
  const SHORT_ROUTE = 'ASSIS/SP → BAURU/SP';

  const rankingChart = ({ width, labels = [LONG_ROUTE, SHORT_ROUTE], display = true }) => {
    const written = [];
    const config = { options: { scales: { y: { ticks: {} } } }, data: { labels, datasets: [{ maxBarThickness: 28 }] } };

    return {
      written,
      width,
      config,
      data: config.data,
      chartArea: { left: 10, right: width - 10 },
      options: { font: { size: 10, lineHeight: 1.2 }, plugins: { stackedLabels: { display } } },
      scales: { y: { options: { ticks: { color: '#52514e' } }, getPixelForTick: index => 50 + index * 56 } },
      ctx: {
        save() {},
        restore() {},
        measureText: text => ({ width: text.length * 6 }),
        fillText: (...args) => written.push(args),
      },
    };
  };

  it('goes above the bars only when the longest name does not fit beside them', () => {
    expect(stacksLabels(rankingChart({ width: 270 }))).toBe(true);
    expect(stacksLabels(rankingChart({ width: 900 }))).toBe(false);
    expect(stacksLabels(rankingChart({ width: 270, labels: [SHORT_ROUTE] }))).toBe(false);
  });

  it('leaves a chart that did not ask for it alone', () => {
    const chart = rankingChart({ width: 270, display: false });

    prepareStackedLabels(chart, {}, { display: false });
    drawStackedLabels(chart);

    expect(stacksLabels(chart)).toBe(false);
    expect(stackedRowOffset(chart)).toBe(0);
    expect(chart.config.options).toEqual({ scales: { y: { ticks: {} } } });
    expect(chart.config.data.datasets).toEqual([{ maxBarThickness: 28 }]);
    expect(chart.written).toEqual([]);
  });

  it('breaks after the arrow a name that does not fit in one line', () => {
    const chart = rankingChart({ width: 270 });

    expect(stackedLabelLines(chart, LONG_ROUTE)).toEqual(['SANTA ISABEL DO IVAI/PR →', 'SAO JOSE DOS CAMPOS/SP']);
    expect(stackedLabelLines(chart, SHORT_ROUTE)).toEqual([SHORT_ROUTE]);
  });

  it('keeps in one line a long name without an arrow', () => {
    const name = 'A'.repeat(80);

    expect(stackedLabelLines(rankingChart({ width: 270 }), name)).toEqual([name]);
  });

  it('writes each name above its bar', () => {
    const chart = rankingChart({ width: 270 });

    drawStackedLabels(chart);

    expect(chart.written).toEqual([
      ['SAO JOSE DOS CAMPOS/SP', 10, 39],
      ['SANTA ISABEL DO IVAI/PR →', 10, 27],
      [SHORT_ROUTE, 10, 95],
    ]);
  });

  it('follows the width of the chart when the phone is rotated', () => {
    const chart = rankingChart({ width: 270 });
    prepareStackedLabels(chart, {}, { display: true });
    const { options, data } = chart.config;

    expect(options.scales.y.ticks.display()).toBe(false);
    expect(options.layout.padding()).toEqual({ top: 14 });
    expect(data.datasets[0].maxBarThickness()).toBe(16);

    chart.width = 900;

    expect(options.scales.y.ticks.display()).toBe(true);
    expect(options.layout.padding()).toEqual({ top: 0 });
    expect(data.datasets[0].maxBarThickness()).toBe(28);
  });
});
