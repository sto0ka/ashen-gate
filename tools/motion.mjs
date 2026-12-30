// Usage: node tools/motion.mjs out/walk/ch1_court [...]. Requires ffmpeg.
// Save five-frame strips, with a second row for the reference if available.
import { openSync, readSync, readFileSync, existsSync, closeSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

for (const prefix of process.argv.slice(2)) scan(prefix)

function scan(prefix) {
  const rows = readFileSync(prefix + '.jsonl', 'utf8').trim().split('\n').map(JSON.parse)
  const {w, h, fov} = rows[0]
  const size = w * h * 3
  const focal = h / (2 * Math.tan(fov * Math.PI / 360))
  const current = openSync(prefix + '.rgb', 'r')
  const old = existsSync(prefix + '.old.rgb') ? openSync(prefix + '.old.rgb', 'r') : null
  if (old && readFileSync(prefix + '.old.jsonl','utf8').trim().split('\n').length !== rows.length)
    throw Error('Reference length mismatch')
  function frame(file, i) {
    const data = Buffer.allocUnsafe(size)
    if (readSync(file, data, 0, size, i * size) !== size) throw Error('Incomplete frame ' + i)
    return data
  }

  // Reduce to half size with a box filter before matching. Work in luma.
  const W = w / 2, H = h / 2
  function luma(rgb) {
    const plane = new Uint8Array(W * H)
    for (let y = 0, k = 0; y < h; y += 2) {
      for (let x = 0, i = y*w*3; x < w; x += 2, i += 6) {
        let sum = 0
        for (let p = i; p <= i + 3*w; p += 3*w)
          sum += rgb[p]+2*rgb[p+1]+rgb[p+2]+rgb[p+3]+2*rgb[p+4]+rgb[p+5]
        plane[k++] = sum >> 4
      }
    }
    return plane
  }

  // A tile can move due to yaw, or expand out from the vanishing point.
  // Test plausible depths along its epipolar line and retain the best match.
  function match(a, b, x, y, i, j) {
    const yaw = rows[i].yaw, turn = rows[j].yaw - yaw
    const dx = rows[j].eye[0]-rows[i].eye[0], dz = rows[j].eye[2]-rows[i].eye[2]
    const right = dx*Math.cos(yaw) - dz*Math.sin(yaw)
    const front = -dx*Math.sin(yaw) - dz*Math.cos(yaw)
    const up = rows[j].eye[1]-rows[i].eye[1]
    const f = focal/2, u = (x-W/2)/f, v = (y-H/2)/f
    let best = Infinity, sign = 0, last = Infinity
    for (const depth of [100,24,12,8,6,4,3,2.5,2,1.6,1.3,1]) {
      const scale = f / (depth - front)
      const px = Math.round(W/2 + (u*depth-right)*scale + turn*f*(1+u*u))
      const py = Math.round(H/2 + (v*depth+up)*scale + turn*f*u*v)
      if (px<4 || px>=W-4 || py<4 || py>=H-4) return [0,0]
      const offset = py*W+px
      if (offset === last) continue
      last = offset
      let abs = 0, diff = 0
      for (let r = -4; r < 4; r += 2) {
        for (let c = -4; c < 4; c += 2) {
          const t = r*W+c
          const d = a[y*W+x+t] - b[offset+t]
          abs += Math.abs(d)
          diff += d
        }
      }
      if (abs < best) { best = abs; sign = diff }
      if (best < 24) break
    }
    return [best/16,sign/16]
  }

  const events = []
  function consider(kind, score, i, x, y) {
    events.push({kind, score: +score.toFixed(1), i, x: x*2, y: y*2})
  }
  let a, b, ref
  for (let i = 0; i < rows.length; i++) {
    const c = luma(frame(current,i))
    if (rows[i].cuts) {
      const name = prefix + '.' + rows[i].n
      const on = luma(readFileSync(name+'.on')), off = luma(readFileSync(name+'.off'))
      let count = 0, peak = 0, pos = 0
      for (let k = 0; k < on.length; k++) {
        const d = Math.abs(on[k]-off[k])
        if (d > 8) count++
        if (d > peak) { peak = d; pos = k }
      }
      if (count >= 6 && peak >= 16) consider('range',count,i,pos%W,Math.floor(pos/W))
    }
    const previous = old ? luma(frame(old,i)) : null
    let jump = 0, flicker = 0, regression = 0
    if (a) {
      for (let y = 8; y < H-8; y += 8) {
        for (let x = 8; x < W-8; x += 8) {
          const [next, after] = match(b,c,x,y,i-1,i)
          if (next >= 10) {
            const [prev, before] = match(b,a,x,y,i-1,i-2)
            const flip = Math.min(next,prev) * (after*before > 0 ? 1 : .5)
            const pop = Math.abs(after) - prev
            if (flip > Math.max(13,flicker)) { flicker = flip; consider('flip',flip,i-1,x,y) }
            if (pop > Math.max(14,jump)) { jump = pop; consider('jump',pop,i-1,x,y) }
          }
          if (old) {
            let sum = 0
            for (let r = -4; r < 4; r++) {
              for (let k = (y+r)*W+x-4; k < (y+r)*W+x+4; k++)
                sum += Math.abs((c[k]-previous[k]) - (b[k]-ref[k]))
            }
            if (sum/64 > Math.max(4,regression)) {
              regression = sum/64
              consider('change',regression,i-1,x,y)
            }
          }
        }
      }
    }
    a = b; b = c; ref = previous
  }

  // Keep distinct local peaks. Each class has its own units and threshold.
  const kept = []
  for (const event of events.sort((a,b) => b.score-a.score)) {
    const {i,kind,x,y,score} = event
    const nearby = kept.filter(e => e.kind === kind)
    if (nearby.some(e => Math.abs(e.i-i) < 24)) continue
    if (kind !== 'range' && nearby.length >= 3) continue
    kept.push(event)
    console.log(prefix, kind, score, rows[i].n, x, y, rows[i].eye.map(v => v.toFixed(1)).join(','), rows[i].cuts ?? '')
    const sources = [current]
    if (old) sources.push(old)
    const width = Math.min(176,w), height = Math.min(112,h)
    const left = Math.max(0,Math.min(w-width,x-width/2))
    const top = Math.max(0,Math.min(h-height,y-height/2))
    const strip = Buffer.alloc(width*5*height*sources.length*3)
    for (const [line,file] of sources.entries()) {
      for (let j = 0; j < 5; j++) {
        const data = frame(file,Math.max(0,Math.min(rows.length-1,i-2+j)))
        for (let r = 0; r < height; r++) {
          const start = ((top+r)*w+left)*3
          data.copy(strip,((line*height+r)*5+j)*width*3,start,start+width*3)
        }
      }
    }
    execFileSync('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',
      width*5+'x'+height*sources.length,'-i','-','-frames:v','1',prefix+'.'+kind+'.'+rows[i].n+'.png'],{input:strip})
  }
  closeSync(current)
  if (old) closeSync(old)
}
