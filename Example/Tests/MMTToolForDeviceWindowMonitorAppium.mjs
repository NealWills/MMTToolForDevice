import assert from 'node:assert/strict';
import { setTimeout as sleep } from 'node:timers/promises';

const server = process.env.APPIUM_URL ?? 'http://127.0.0.1:4723';
const bundleId = 'org.cocoapods.demo.MMTToolForDevice-Example';
const args = process.argv.slice(2);
assert.ok(args.length === 0 || (args.length === 1 && ['--rotation', '--duo'].includes(args[0])), 'Usage: node MMTToolForDeviceWindowMonitorAppium.mjs [--rotation|--duo]');
const mode = args[0];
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
        const context = /Device type: (\w+)\s+Orientation: (Portrait|Upside-down portrait|Landscape left|Landscape right|Unknown)\b/;
        const primaryContext = after.first.text.match(context);
        assert.ok(primaryContext, 'Expected resize device and interface orientation.');
        assert.deepEqual(after.second.text.match(context)?.slice(1), primaryContext.slice(1));
    } else {
        assert.equal(after.second.text, before.second.text, 'Removed/released delegate must not receive events.');
    }
    console.log(JSON.stringify({ size: after.first.size, primaryEvents: delta, secondaryEvents: changes(after.second, before.second) }));
}

async function ensureSecondaryObserver() {
    if (await label('releaseResizeObserver') === 'Create observer') await click('releaseResizeObserver');
    if (await label('toggleResizeObserver') === 'Add observer') await click('toggleResizeObserver');
}

async function verifyWindowResizing() {
    await ensureSecondaryObserver();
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
}

async function rotationStatus() {
    const text = await label('interfaceRotationInfo');
    const status = text.match(/^Rotation: (.+)\s+Rotations: (\d+)$/);
    assert.ok(status, `Missing interface rotation status: ${text}`);
    return { direction: status[1], count: Number(status[2]) };
}

async function verifyInterfaceRotation() {
    assert.equal(await command('GET', '/orientation'), 'PORTRAIT', 'Start the Example in portrait.');
    const initial = await rotationStatus();
    const device = await label('deviceInfo');
    let expectedCount = initial.count;
    let landscapeSize;

    // WebDriverAgent rotates the device, so the app's interface uses the opposite landscape side.
    for (const [z, direction] of [[90, 'Landscape left'], [270, 'Landscape right'], [0, 'Portrait']]) {
        await command('POST', '/rotation', { x: 0, y: 0, z });
        const deadline = Date.now() + 5_000;
        let status = await rotationStatus();
        while (status.count === expectedCount && Date.now() < deadline) {
            await sleep(200);
            status = await rotationStatus();
        }
        assert.deepEqual(status, { direction, count: ++expectedCount });
        if (z !== 0) {
            const { width, height } = await hierarchyFrame('XCUIElementTypeWindow', { visible: 'true' });
            assert.ok(width > height, `Expected a landscape window, got ${width} x ${height}.`);
            if (landscapeSize) {
                assert.deepEqual([width, height], landscapeSize, 'The 180-degree rotation should leave the window size unchanged.');
            }
            landscapeSize = [width, height];
        }
        console.log(`PASS: rotation callback #${status.count}: ${status.direction}`);
    }

    await command('POST', '/rotation', { x: 0, y: 0, z: 0 });
    await sleep(300);
    assert.deepEqual(await rotationStatus(), { direction: 'Portrait', count: expectedCount });
    assert.equal(await label('deviceInfo'), device, 'Rotation must not alter fixed screen dimensions or device classification.');
    console.log('PASS: repeating the same orientation produces no extra callback');
}

async function verifyDuoDelegateEvents() {
    assert.match(await label('deviceInfo'), /Simulator version: simulatorIphoneDuo/);
    await ensureSecondaryObserver();
    const originalAngle = await execute('mobile: getSimulatedHingeAngle', {});
    const originalRotation = await command('GET', '/rotation');
    const selectDisplay = (currentDisplayId) => command('POST', '/appium/settings', { settings: { currentDisplayId } });
    const setRotation = (z) => command('POST', '/rotation', { x: 0, y: 0, z });
    const normalize = (text) => text.replace(/\s+/g, ' ').trim();
    async function setAngle(angle) {
        await execute('mobile: setSimulatedHingeAngle', { angle });
        const actual = await execute('mobile: getSimulatedHingeAngle', {});
        assert.ok(Math.abs(actual - angle) <= 1, `Expected ${angle} degrees, got ${actual}.`);
        await sleep(1000);
    }
    async function listenerCounts() {
        const text = await label('secondaryResizeInfo');
        const counts = text.match(/Rotations: (\d+), Hinge changes: (\d+)/);
        assert.ok(counts, `Expected secondary rotation and hinge counts: ${text}`);
        return counts.slice(1).map(Number);
    }

    try {
        await setAngle(180);
        await selectDisplay(3);
        await setRotation(0);
        await sleep(400);
        const initial = await rotationStatus();
        assert.equal(initial.direction, 'Portrait');
        const [rotationCount, hingeCount] = await listenerCounts();
        const direction = 'Landscape left';
        await setRotation(90);
        const deadline = Date.now() + 5_000;
        let status = await rotationStatus();
        while (status.count === initial.count && Date.now() < deadline) {
            await sleep(200);
            status = await rotationStatus();
        }
        assert.deepEqual(status, { direction, count: initial.count + 1 });
        const rotation = normalize(await label('rotationHingeInfo'));
        assert.ok(rotation.startsWith(`Rotation: ${initial.direction} → ${direction} `), rotation);
        assert.match(rotation, /Window at rotation: [\d.]+ x [\d.]+ pt Hinge at rotation: Fully open$/);
        assert.ok(normalize(await label('secondaryResizeInfo')).includes(rotation), 'Both listeners must show the same rotation payload.');
        assert.deepEqual(await listenerCounts(), [rotationCount + 1, hingeCount]);
        console.log(`PASS: both listeners display ${rotation}`);

        await setAngle(90);
        const hinge = normalize(await label('hingeInfo'));
        assert.match(hinge, new RegExp(`^Hinge: Fully open → Partially open Window at update: [\\d.]+ x [\\d.]+ pt Rotation at update: ${direction}$`));
        assert.ok(normalize(await label('secondaryResizeInfo')).includes(hinge), 'Both listeners must show the same hinge payload.');
        assert.deepEqual(await listenerCounts(), [rotationCount + 1, hingeCount + 1]);
        console.log(`PASS: both listeners display ${hinge}`);

        const primary = parseStatus(await label('primaryResizeInfo'));
        const secondary = parseStatus(await label('secondaryResizeInfo'));
        assert.match(primary.text, /Resize: Ended\s+Device type: simulatorIphoneDuo\s+Orientation: Landscape left/);
        assert.match(secondary.text, /Resize: Ended\s+Device type: simulatorIphoneDuo\s+Orientation: Landscape left/);
        assert.ok(primary.size?.[0] > primary.size?.[1], 'Expected a landscape window resize.');
        assert.deepEqual(secondary.size, primary.size);
        console.log(`PASS: both listeners display a ${primary.size.join(' x ')} pt resize with device and orientation`);
    } finally {
        await setAngle(originalAngle);
        await selectDisplay(null);
        await command('POST', '/rotation', originalRotation);
    }
}

try {
    if (!sessionId) {
        assert.ok(process.env.SIMULATOR_UDID, 'Set SIMULATOR_UDID to the booted simulator ID.');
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
    if (mode === '--rotation') {
        await verifyInterfaceRotation();
    } else if (mode === '--duo') {
        await verifyDuoDelegateEvents();
    } else {
        await verifyWindowResizing();
    }
} finally {
    if (sessionId) {
        await context(bundleId);
        await command('DELETE', '');
    }
}
