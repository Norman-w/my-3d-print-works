// @ndds-shape {"schemaVersion":1,"shapeId":"k11c_ref_heatsink_fan_v1","moduleName":"k11c_ref_heatsink_fan","units":"mm","frame":{"origin":{"x":0,"y":0,"z":0},"xAxis":{"x":1,"y":0,"z":0},"yAxis":{"x":0,"y":1,"z":0},"zAxis":{"x":0,"y":0,"z":1}},"producerVersion":"ndds-shape-emitter/1.1","provenance":{"role":"reference-only","source":"docs/board-reference.json"},"definition":{"kind":"boolean","operation":"union","operands":[{"kind":"box","origin":{"x":44.5,"y":24.5,"z":1.6},"width":40,"depth":40,"height":11.2},{"kind":"boolean","operation":"difference","operands":[{"kind":"box","origin":{"x":44.5,"y":24.5,"z":12.8},"width":40,"depth":40,"height":10},{"kind":"cylinder","origin":{"x":64.5,"y":44.5,"z":12.6},"radius":18,"height":10.4,"facets":48}]},{"kind":"cylinder","origin":{"x":64.5,"y":44.5,"z":12.8},"radius":7,"height":9.6,"facets":32}]},"fingerprint":"a1d0ae1a312b857d01e86d7f7dfcc82c691352644161d7d6e9794bb4f3a95c9a"}
module k11c_ref_heatsink_fan() {
  union() {
    translate([44.5, 24.5, 1.6000000000000001]) cube([40, 40, 11.199999999999999], center=false);
    difference() {
      translate([44.5, 24.5, 12.800000000000001]) cube([40, 40, 10], center=false);
      translate([64.5, 44.5, 12.6]) cylinder(h=10.4, r=18, center=false, $fn=48);
    }
    translate([64.5, 44.5, 12.800000000000001]) cylinder(h=9.5999999999999996, r=7, center=false, $fn=32);
  }
}

k11c_ref_heatsink_fan();
