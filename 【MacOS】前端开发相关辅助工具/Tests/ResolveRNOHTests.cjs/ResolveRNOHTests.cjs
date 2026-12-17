// Jobs — 离线校验 RNOH 稳定标签、工程范围和 npm / OHPM 交集。
'use strict'
const assert = require('node:assert/strict')
const { highest, adapterConstraints } = require('../../Support/ResolveRNOH.cjs/ResolveRNOH.cjs')
const semver = require(require.resolve('semver', { paths: [process.argv[2] || process.cwd(), __dirname] }))
const js = '@react-native-oh/react-native-harmony'
const native = '@rnoh/react-native-openharmony'
const manifest = { private: true, dependencies: { [js]: '0.86.1' } }
const modules = [{ manifest: { dependencies: { [native]: '0.86.1' } } }]
assert.deepEqual(adapterConstraints(manifest, modules), ['0.86.1', '0.86.1'])
manifest.jobsRNOH = { versionPolicy: 'highest-compatible-stable' }
assert.deepEqual(adapterConstraints(manifest, modules), [])
manifest.overrides = { [js]: '<0.86.4' }
modules[0].manifest.dependencies[native] = 'file:local.har'
assert.deepEqual(adapterConstraints(manifest, modules), ['<0.86.4', 'file:local.har'])
const npm = { 'dist-tags': { latest: '0.86.11', '0.86-rc': '0.86.11', '0.86-stable': '0.86.10' }, versions: {} }
const ohpm = { versions: {} }
for (const version of ['0.86.2','0.86.3','0.86.8','0.86.10','0.86.11','0.86.9-beta.1','0.86.12']) {
  npm.versions[version] = { peerDependencies: { 'react-native': '0.86.3' } }
  ohpm.versions[version] = { compatibleSdkVersion: 12 }
}
npm.versions['0.86.8'].peerDependencies['react-native'] = '0.86.9'
const select = (...constraints) => highest(semver, npm, ohpm, '0.86.3', constraints, 12)
assert.equal(select(), '0.86.10')
assert.equal(select('^0.86.0', '<0.86.10'), '0.86.3')
assert.equal(select('0.86.2'), '0.86.2')
assert.equal(select('file:../local.har'), undefined)
assert.equal(highest(semver, npm, ohpm, '0.88.1', []), undefined)
ohpm.versions['0.86.10'].compatibleSdkVersion = 13
assert.equal(select(), '0.86.3')
ohpm.versions['0.86.10'].compatibleSdkVersion = '5.0.1(13)'
assert.equal(select(), '0.86.3')
ohpm.versions['0.86.10'].compatibleSdkVersion = '26.0.0'
assert.equal(highest(semver, npm, ohpm, '0.86.3', [], 25), '0.86.3')
assert.equal(highest(semver, npm, ohpm, '0.86.3', [], 26), '0.86.10')
delete ohpm.versions['0.86.10']
delete ohpm.versions['0.86.3']
assert.equal(select(), '0.86.2')
npm.versions['0.86.2'].deprecated = 'unsupported'
assert.equal(select(), undefined)
delete npm['dist-tags']['0.86-stable']
assert.equal(select(), undefined)
console.log('RNOH version checks passed')
