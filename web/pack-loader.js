// A single, versioned patch against the checked-in pack. Use the Godot
// preload API so no second full-size copy of the pack is needed in JS.
const updateKey = new URL(document.currentScript.src).searchParams.get('v');

async function gameBytes(progress) {
	const [base, patch] = await Promise.all([
		fetch(GODOT_CONFIG.mainPack), loadPatch(),
	]);
	if (!base.ok) throw Error('Game download failed. Refresh to retry.');
	const bytes = patch;
	const end = 4 + new DataView(bytes).getUint32(0, true);
	const plan = JSON.parse(new TextDecoder().decode(new Uint8Array(bytes, 4, end-4)));
	if (!plan.digest.startsWith(updateKey) || plan.base !== GODOT_CONFIG.fileSizes['index.pck']) {
		throw Error('A new game version is available. Refresh to reload.');
	}
	const game = new Uint8Array(plan.size);
	for (const [pos, dest, size] of plan.edits) {
		game.set(new Uint8Array(bytes, end+pos, size), dest);
	}
	const reader = base.body.getReader();
	let offset = 0;
	let index = 0;
	while (true) {
		const {done, value} = await reader.read();
		if (done) break;
		const limit = offset + value.length;
		while (index < plan.same.length) {
			const [pos, dest, size] = plan.same[index];
			if (pos >= limit) break;
			const start = Math.max(pos, offset);
			game.set(value.subarray(start-offset, Math.min(limit, pos+size)-offset), dest+start-pos);
			if (pos+size > limit) break;
			index++;
		}
		offset = limit;
		progress(offset, plan.base);
	}
	if (offset !== plan.base || index !== plan.same.length) throw Error('Incomplete game download. Refresh to retry.');
	return game;
}

// GitHub Pages limits individual binary API uploads. The patch is stored as
// cache-busted chunks and reassembled in memory before applying it.
async function loadPatch() {
	const manifestResponse = await fetch('update-parts.json?v=' + updateKey);
	if (!manifestResponse.ok) throw Error('Game update manifest unavailable. Refresh to retry.');
	const manifest = await manifestResponse.json();
	const chunks = await Promise.all(manifest.files.map(path =>
		fetch(path + '?v=' + updateKey).then(response => {
			if (!response.ok) throw Error('Game update chunk unavailable. Refresh to retry.');
			return response.arrayBuffer();
		})
	));
	const total = chunks.reduce((sum, chunk) => sum + chunk.byteLength, 0);
	const bytes = new Uint8Array(total);
	let offset = 0;
	for (const chunk of chunks) {
		bytes.set(new Uint8Array(chunk), offset);
		offset += chunk.byteLength;
	}
	return bytes.buffer;
}

window.startSector = async function (options) {
	await Promise.all([
		engine.init(GODOT_CONFIG.executable),
		gameBytes(options.onProgress).then(buffer => engine.preloadFile(buffer.buffer, 'index.pck')),
	]);
	return engine.start({args: ['--main-pack', 'index.pck', ...GODOT_CONFIG.args]});
};
