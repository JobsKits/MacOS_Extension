// Three.js 0.187.0 · three/examples/jsm/geometries/RoundedBoxGeometry.js
// Rebuild with esbuild Scene.js --bundle --minify --outfile=Scene.runtime.js
import {
  Scene,
  OrthographicCamera,
  WebGLRenderer,
  Color,
  Group,
  DirectionalLight,
  HemisphereLight,
  Mesh,
  MeshStandardMaterial,
  Raycaster,
  Vector2,
  CanvasTexture,
  SRGBColorSpace,
  PlaneGeometry,
} from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'

window.createStack = function (canvas, kind, change) {
  const renderer = new WebGLRenderer({ canvas, alpha: true, antialias: true })
  renderer.setPixelRatio(Math.min(2, devicePixelRatio))
  const world = new Scene(),
    camera = new OrthographicCamera(-4, 4, 3, -3, 0.1, 60)
  camera.position.set(6, 5.8, 9)
  camera.lookAt(0, 0, 0)
  const light = new DirectionalLight(0xfff7ed, 2.25)
  light.position.set(4, 8, 5)
  world.add(new HemisphereLight(0xffffff, 0xbac6e2, 1.95), light)
  const rack = new Group()
  world.add(rack)
  const book = kind === 'docs',
    kit = kind === 'software'
  const colors = book
    ? [0x2458c5, 0xff693a, 0x182d54]
    : kit
      ? [0x006f65, 0xed6033, 0x293c46]
      : [0xf15418, 0x19345d, 0x3279e6]
  const layers = []
  function block(parent, w, h, d, x, y, z, color, r = 0.035) {
    const mesh = new Mesh(
      new RoundedBoxGeometry(w, h, d, 2, r),
      new MeshStandardMaterial({ color, roughness: 0.55 }),
    )
    mesh.position.set(x, y, z)
    parent.add(mesh)
    return mesh
  }
  function mark(group, index, height) {
    const stamp = document.createElement('canvas')
    stamp.width = 768
    stamp.height = 512
    const c = stamp.getContext('2d')
    c.fillStyle = '#ffffff'
    c.font = 'bold 44px monospace'
    c.fillText('J / K', 40, 68)
    c.fillText('0' + (index + 1), 654, 68)
    c.fillRect(40, 94, 688, 3)
    c.fillRect(40, 423, 220, 7)
    c.fillRect(40, 450, 140, 6)
    for (let j = 0; j < 42; j++) c.fillRect(492 + j * 5.5, 411, j % 4 === 1 ? 5 : 2, 48)
    c.font = 'bold 138px monospace'
    c.fillText(book ? 'Aa' : kit ? '[+]' : '</>', 40, 300)
    const tex = new CanvasTexture(stamp)
    tex.colorSpace = SRGBColorSpace
    tex.anisotropy = 4
    const plate = new Mesh(
      new PlaneGeometry(3.48, 2.3),
      new MeshStandardMaterial({ map: tex, transparent: true }),
    )
    plate.rotation.x = -Math.PI / 2
    plate.position.y = height
    group.add(plate)
  }
  colors.forEach((color, i) => {
    const g = new Group()
    layers.push(g)
    rack.add(g)
    if (book) {
      for (const y of [-0.23, 0.23]) block(g, 3.75, 0.075, 2.47, 0, y, 0, color)
      block(g, 3.56, 0.41, 2.33, -0.04, 0, 0, 0xfff6dd)
      block(g, 0.18, 0.53, 2.46, -1.83, 0, 0, color, 0.085)
      for (let j = -2; j <= 2; j++) block(g, 3.48, 0.008, 2.345, -0.04, j * 0.064, 0, 0xe2d2b4)
      block(g, 0.29, 0.038, 0.55, 1.06 - i * 0.31, 0.009, 1.23, colors[(i + 1) % 3])
      mark(g, i, 0.271)
    } else {
      block(g, 3.68, 0.59, 2.44, 0, 0, 0, color, 0.13)
      block(g, 3.7, 0.12, 2.45, 0, 0.19, 0, new Color(color).multiplyScalar(1.12), 0.055)
      block(g, 2.1, 0.13, 0.035, -0.48, -0.06, 1.22, 0x182334)
      block(g, 0.52 + i * 0.5, 0.06, 0.05, -1.2 + i * 0.25, -0.06, 1.23, 0xd3ffce)
      for (let j = 0; j < 3; j++)
        block(g, 0.095, 0.095, 0.048, 0.97 + 0.2 * j, -0.06, 1.22, j === i ? 0xffdb70 : 0xffffff, 0.045)
      for (let j = 0; j < 9; j++) block(g, 0.045, 0.21, 0.045, 1.838, -0.04, 0.7 - j * 0.17, 0x172637)
      if (kit) block(g, 0.85, 0.065, 0.25, 0.95, 0.3, -0.94, 0xfcd781)
      mark(g, i, 0.302)
    }
  })
  const reduce = matchMedia('(prefers-reduced-motion: reduce)')
  let active = 0,
    visible = false,
    frame,
    drag,
    angle = 0,
    lost = false
  function draw() {
    frame = 0
    if (!visible || lost) return
    let moving = false
    layers.forEach((g, i) => {
      const dx = (active === i ? 0.52 : -0.16) - g.position.x
      const dy = (1 - i) * 0.94 - g.position.y
      if (Math.abs(dx) + Math.abs(dy) > 0.003) moving = true
      g.position.x += dx * (reduce.matches ? 1 : 0.19)
      g.position.y += dy * (reduce.matches ? 1 : 0.19)
      g.rotation.y = (i - 1) * 0.09
    })
    rack.rotation.y = angle
    renderer.render(world, camera)
    if (moving) request()
  }
  function request() {
    if (!frame) frame = requestAnimationFrame(draw)
  }
  new ResizeObserver(() => {
    const w = canvas.clientWidth,
      h = canvas.clientHeight
    if (!w || !h) return
    const top = Math.max(2.75, (3.12 * h) / w)
    camera.top = top
    camera.bottom = -top
    camera.right = (top * w) / h
    camera.left = -camera.right
    camera.updateProjectionMatrix()
    renderer.setSize(w, h, false)
    request()
  }).observe(canvas)
  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting
    request()
  }).observe(canvas)
  canvas.addEventListener('webglcontextlost', (e) => {
    e.preventDefault()
    lost = true
    canvas.parentElement.classList.remove('ready')
  })
  canvas.addEventListener('webglcontextrestored', () => {
    lost = false
    canvas.parentElement.classList.add('ready')
    request()
  })
  canvas.addEventListener('pointerdown', (e) => {
    drag = { x: e.clientX, angle }
    canvas.setPointerCapture(e.pointerId)
  })
  canvas.addEventListener('pointermove', (e) => {
    if (!drag) return
    angle = drag.angle + (e.clientX - drag.x) * 0.013
    request()
  })
  canvas.addEventListener('pointercancel', () => (drag = null))
  canvas.addEventListener('pointerup', (e) => {
    if (!drag) return
    const moved = Math.abs(e.clientX - drag.x)
    drag = null
    if (moved > 5) return
    const b = canvas.getBoundingClientRect(),
      ray = new Raycaster()
    ray.setFromCamera(
      new Vector2((2 * (e.clientX - b.left)) / b.width - 1, 1 - (2 * (e.clientY - b.top)) / b.height),
      camera,
    )
    const hit = ray.intersectObjects(layers, true)[0]
    if (hit) change(layers.indexOf(hit.object.parent))
  })
  canvas.parentElement.classList.add('ready')
  return (index) => {
    active = index
    request()
  }
}
