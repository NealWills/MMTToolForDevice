import assert from 'node:assert/strict';
import { setTimeout as sleep } from 'node:timers/promises';

const server = process.env.APPIUM_URL ?? 'http://127.0.0.1:4723';
const bundleId = 'org.cocoapods.demo.MMTToolForDevice-Example';
let sessionId = process.env.APPIUM_SESSION_ID;
let screenHandle;
if (process.env.RESIZE_HANDLE_X !== undefined || process.env.RESIZE_HANDLE_Y !== undefined) {
    screenHandle = { x: Number(process.env.RESIZE_HANDLE_X), y: Number(process.env.RESIZE_HANDLE_Y) };
    assert.ok(Number.isFinite(screenHandle.x) && Number.isFinite(screenHandle.y), 'Provide both resize-handle coordinates in screen points.');
}

async function request(method, path, body) {
    const response = await fetch(`${server}${path}`, {
        method,
        headers: { 'Content-Type': 'application/json' },
        body: body === undefined ? undefined : JSON.stringify(body),
        signal: AbortSignal.timeout(240_000),
    });
    const result = await response.json();
    assert.ok(response.ok && !result.value?.error, JSON.stringify(result));
    return result.value;
}

const command = (method, path, body) => request(method, `/session/${sessionId}${path}`, body);
const context = (app) => command('POST', '/appium/settings', { settings: { defaultActiveApplication: app } });
const execute = (script, args) => command('POST', '/execute/sync', { script, args: [args] });

async function element(using, value) {
    const found = await command('POST', '/element', { using, value });
    return found['element-6066-11e4-a52e-4f735466cecf'];
}

async function label(identifier) {
    const id = await element('accessibility id', identifier);
    return command('GET', `/element/${id}/attribute/label`);
}

async function click(identifier) {
    const id = await element('accessibility id', identifier);
    await command('POST', `/element/${id}/click`, {});
}

function parseStatus(text) {
    const size = text.match(/Window: ([\d.]+) x ([\d.]+) pt/);
    const counts = text.match(/Began: (\d+), Resizing: (\d+), Ended: (\d+), Cancelled: (\d+)/);
    assert.ok(counts, `Missing event counts: ${text}`);
    return { text, size: size?.slice(1).map(Number), counts: counts.slice(1).map(Number) };
}

async function snapshot() {
    await context(bundleId);
    return {
        first: parseStatus(await label('primaryResizeInfo')),
        second: parseStatus(await label('secondaryResizeInfo')),
        device: await label('deviceInfo'),
        frame: await hierarchyFrame('XCUIElementTypeWindow', { visible: 'true' }),
    };
}

async function hierarchyFrame(type, attributes) {
    const source = await command('GET', '/source');
    const tag = source.match(new RegExp(`<${type}\\b[^>]*>`, 'g'))?.find((item) =>
        Object.entries(attributes).every(([name, value]) => item.includes(`${name}="${value}"`))
    );
    assert.ok(tag, `System window element not found: ${JSON.stringify(attributes)}`);
    return Object.fromEntries(['x', 'y', 'width', 'height'].map((name) => {
        const match = tag.match(new RegExp(`\\b${name}="([\\d.-]+)"`));
        assert.ok(match, `Missing ${name}: ${tag}`);
        return [name, Number(match[1])];
    }));
}

function changes(after, before) {
    return after.counts.map((count, index) => count - before.counts[index]);
}

async function dragWindow(dx, dy) {
    const before = await snapshot();
    await context('com.apple.springboard');
    let start = screenHandle;
    if (!start) {
        const rect = await hierarchyFrame('XCUIElementTypeOther', {
            name: 'resize-grabber',
            label: 'Resize MMTToolForDevice_Example',
            value: 'Bottom Right',
            visible: 'true',
        });
        start = { x: rect.x + 12, y: rect.y + 12 };
    }
    await execute('mobile: dragFromToForDuration', {
        duration: 0.3,
        fromX: start.x,
        fromY: start.y,
        toX: start.x + dx,
        toY: start.y + dy,
    });
    await sleep(800);
    const state = await snapshot();
    assert.ok(Math.abs(state.first.size[0] - state.frame.width) <= 1, 'Reported width must match the accessible app window.');
    assert.ok(Math.abs(state.first.size[1] - state.frame.height) <= 1, 'Reported height must match the accessible app window.');
    if (screenHandle) {
        screenHandle.x += state.first.size[0] - before.first.size[0];
        screenHandle.y += state.first.size[1] - before.first.size[1];
    }
    return state;
}

function verifyResize(before, after, bothDelegates) {
    const delta = changes(after.first, before.first);
    assert.notEqual(after.first.size[0], before.first.size[0], 'Dragging must change the real window width.');
    assert.notEqual(after.first.size[1], before.first.size[1], 'Dragging must change the real window height.');
    assert.ok(delta[0] > 0 && delta[1] > 0 && delta[2] > 0, `Expected begin/resize/end, got ${delta}`);
    assert.match(after.first.text, /Resize: Ended/);
    assert.equal(after.device, before.device, 'Window resizing must not alter screen dimensions or device classification.');
    if (bothDelegates) {
        assert.deepEqual(after.second.size, after.first.size);
        assert.deepEqual(changes(after.second, before.second), delta);
    } else {
        assert.equal(after.second.text, before.second.text, 'Removed/released delegate must not receive events.');
    }
    console.log(JSON.stringify({ size: after.first.size, primaryEvents: delta, secondaryEvents: changes(after.second, before.second) }));
}

try {
    if (!sessionId) {
        assert.ok(process.env.SIMULATOR_UDID, 'Set SIMULATOR_UDID to the booted iPad simulator ID.');
        const session = await request('POST', '/session', {
            capabilities: {
                alwaysMatch: {
                    platformName: 'iOS',
                    'appium:automationName': 'XCUITest',
                    'appium:udid': process.env.SIMULATOR_UDID,
                    'appium:bundleId': bundleId,
                    'appium:noReset': true,
                    'appium:shouldTerminateApp': false,
                    'appium:newCommandTimeout': 600,
                    'appium:waitForIdleTimeout': 0,
                },
            },
        });
        sessionId = session.sessionId;
    }
    await context(bundleId);
    if (await label('releaseResizeObserver') === 'Create observer') await click('releaseResizeObserver');
    if (await label('toggleResizeObserver') === 'Add observer') await click('toggleResizeObserver');
    await sleep(800);

    let before = await snapshot();
    let after = await dragWindow(-80, -100);
    verifyResize(before, after, true);
    console.log('PASS: both delegates receive matching real window resize events');

    await click('toggleResizeObserver');
    assert.equal(await label('toggleResizeObserver'), 'Add observer');
    before = await snapshot();
    after = await dragWindow(70, 90);
    verifyResize(before, after, false);
    console.log('PASS: explicit removal stops only the second delegate');

    await click('toggleResizeObserver');
    before = await snapshot();
    after = await dragWindow(-60, -80);
    verifyResize(before, after, true);
    console.log('PASS: re-registration restores delivery');

    await click('releaseResizeObserver');
    assert.match(await label('secondaryResizeInfo'), /Delegate 2 released: Yes/);
    before = await snapshot();
    after = await dragWindow(60, 80);
    verifyResize(before, after, false);
    console.log('PASS: deallocation without removeDelegate leaves no retained observer or callbacks');

    await click('releaseResizeObserver');
    before = await snapshot();
    after = await dragWindow(-40, -60);
    verifyResize(before, after, true);
    console.log('PASS: a new observer receives callbacks; Example remains running');
} finally {
    if (sessionId) {
        await context(bundleId);
        await command('DELETE', '');
    }
}
