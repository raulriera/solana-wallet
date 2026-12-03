// Draws a capture in a device frame. The pages that show captures load it.

function element(tag, className, style, parent) {
  const node = document.createElement(tag);
  node.className = className;
  Object.assign(node.style, style);
  parent.appendChild(node);
  return node;
}

const rim = 5;
function shortSide(capture, scale) { return Math.min(...capture.size) * scale; }
function bezelWidth(capture, scale) { return Math.round(shortSide(capture, scale) * 0.0197); }
function outerWidth(capture, scale) { return capture.size[0] * scale + 2 * (bezelWidth(capture, scale) + rim); }

function frame(capture, scale, x, y, rotation, z) {
  const [width, height] = capture.size.map(side => side * scale);
  const portrait = height > width;
  const bezel = bezelWidth(capture, scale);
  const radius = Math.round(shortSide(capture, scale) * (portrait ? 0.1368 : 0.045));
  const rimNode = element("div", "", {
    position: "absolute", left: x + "px", top: y + "px", zIndex: z, padding: rim + "px",
    borderRadius: radius + bezel + rim + "px", transform: `rotate(${rotation}deg)`,
    background: "linear-gradient(135deg, #8a8a90 0%, #3a3a3e 22%, #1c1c1e 50%, #3a3a3e 78%, #8a8a90 100%)",
    boxShadow: "0 60px 140px rgba(0, 0, 0, .65)"
  }, document.body);
  const bezelNode = element("div", "", { background: "#050506", padding: bezel + "px", borderRadius: radius + bezel + "px" }, rimNode);
  const screen = element("div", "", {
    position: "relative", overflow: "hidden", width: width + "px", height: height + "px", borderRadius: radius + "px"
  }, bezelNode);
  element("img", "", { display: "block", width: "100%", height: "100%" }, screen).src = capture.url;
  if (portrait) {
    const islandWidth = width * 0.3134, islandHeight = width * 0.092;
    element("div", "", {
      position: "absolute", background: "#000", left: (width - islandWidth) / 2 + "px", top: width * 0.0274 + "px",
      width: islandWidth + "px", height: islandHeight + "px", borderRadius: islandHeight / 2 + "px"
    }, screen);
  }
}
