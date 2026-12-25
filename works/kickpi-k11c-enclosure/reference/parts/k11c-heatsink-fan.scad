// @ndds-shape {"schemaVersion":1,"shapeId":"k11c_ref_heatsink_fan_v12","moduleName":"k11c_ref_heatsink_fan","units":"mm","frame":{"origin":{"x":0,"y":0,"z":0},"xAxis":{"x":1,"y":0,"z":0},"yAxis":{"x":0,"y":1,"z":0},"zAxis":{"x":0,"y":0,"z":1}},"producerVersion":"ndds-shape-emitter/1.1","provenance":{"coordSystem":"right-handed-3d","role":"reference-only","source":"docs/board-reference.json"},"definition":{"kind":"boolean","operation":"union","operands":[{"kind":"box","origin":{"x":44.5,"y":10.5,"z":1.6},"width":40,"depth":40,"height":12.2},{"kind":"boolean","operation":"difference","operands":[{"kind":"box","origin":{"x":44.5,"y":10.5,"z":13.8},"width":40,"depth":40,"height":10},{"kind":"cylinder","origin":{"x":64.5,"y":30.5,"z":13.6},"radius":18,"height":10.4,"facets":48}]},{"kind":"cylinder","origin":{"x":64.5,"y":30.5,"z":13.8},"radius":7,"height":9.6,"facets":32}]},"fingerprint":"9a67510c72b21fbc7facb23a494a5b5eeb82f9222be700c67ebd1c96b1e32e81"}
module k11c_ref_heatsink_fan() {
  union() {
    translate([44.5, 10.5, 1.6000000000000001]) cube([40, 40, 12.199999999999999], center=false);
    difference() {
      translate([44.5, 10.5, 13.800000000000001]) cube([40, 40, 10], center=false);
      translate([64.5, 30.5, 13.6]) cylinder(h=10.4, r=18, center=false, $fn=48);
    }
    translate([64.5, 30.5, 13.800000000000001]) cylinder(h=9.5999999999999996, r=7, center=false, $fn=32);
  }
}

k11c_ref_heatsink_fan();
