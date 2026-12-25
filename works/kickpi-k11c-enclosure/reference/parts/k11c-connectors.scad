// @ndds-shape {"schemaVersion":1,"shapeId":"k11c_ref_connectors_v12","moduleName":"k11c_ref_connectors","units":"mm","frame":{"origin":{"x":0,"y":0,"z":0},"xAxis":{"x":1,"y":0,"z":0},"yAxis":{"x":0,"y":1,"z":0},"zAxis":{"x":0,"y":0,"z":1}},"producerVersion":"ndds-shape-emitter/1.1","provenance":{"coordSystem":"right-handed-3d","role":"reference-only","source":"docs/board-reference.json"},"definition":{"kind":"boolean","operation":"union","operands":[{"kind":"box","origin":{"x":7,"y":62,"z":1.6},"width":9.2,"depth":16,"height":11},{"kind":"box","origin":{"x":20.3,"y":66,"z":1.6},"width":9,"depth":10.8,"height":3.3},{"kind":"box","origin":{"x":34.9,"y":63,"z":1.6},"width":6,"depth":12.5,"height":5.5},{"kind":"box","origin":{"x":47.2,"y":63,"z":1.6},"width":15,"depth":13.5,"height":6},{"kind":"box","origin":{"x":68.5,"y":61,"z":1.6},"width":14,"depth":17.5,"height":16},{"kind":"box","origin":{"x":85.5,"y":59,"z":1.6},"width":16,"depth":18.5,"height":13.8},{"kind":"box","origin":{"x":0,"y":9.5,"z":1.6},"width":13,"depth":14,"height":2.6},{"kind":"box","origin":{"x":0,"y":23.8,"z":1.6},"width":5.5,"depth":4,"height":4.5},{"kind":"box","origin":{"x":0,"y":30.8,"z":1.6},"width":5.5,"depth":4.4,"height":4.5},{"kind":"box","origin":{"x":0,"y":39.5,"z":1.6},"width":5,"depth":18,"height":2.5},{"kind":"box","origin":{"x":0,"y":39,"z":-2},"width":5,"depth":15,"height":2},{"kind":"box","origin":{"x":7.45,"y":0,"z":1.6},"width":38.1,"depth":5.5,"height":8.5},{"kind":"box","origin":{"x":48,"y":0,"z":1.6},"width":17.5,"depth":5,"height":2.5},{"kind":"box","origin":{"x":67.5,"y":-0.5,"z":1.6},"width":10.5,"depth":6.5,"height":5.5},{"kind":"box","origin":{"x":78.5,"y":-0.5,"z":1.6},"width":10.5,"depth":6.5,"height":5.5},{"kind":"box","origin":{"x":106.5,"y":63,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":106.5,"y":58,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":106.5,"y":53,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":91.5,"y":8,"z":1.6},"width":14.5,"depth":14.5,"height":2.8}]},"fingerprint":"4af16e8d770d5d8944ebf588e51a5d05a79eda3c6b33393f9dde39b758763878"}
module k11c_ref_connectors() {
  union() {
    translate([7, 62, 1.6000000000000001]) cube([9.1999999999999993, 16, 11], center=false);
    translate([20.300000000000001, 66, 1.6000000000000001]) cube([9, 10.800000000000001, 3.2999999999999998], center=false);
    translate([34.899999999999999, 63, 1.6000000000000001]) cube([6, 12.5, 5.5], center=false);
    translate([47.200000000000003, 63, 1.6000000000000001]) cube([15, 13.5, 6], center=false);
    translate([68.5, 61, 1.6000000000000001]) cube([14, 17.5, 16], center=false);
    translate([85.5, 59, 1.6000000000000001]) cube([16, 18.5, 13.800000000000001], center=false);
    translate([0, 9.5, 1.6000000000000001]) cube([13, 14, 2.6000000000000001], center=false);
    translate([0, 23.800000000000001, 1.6000000000000001]) cube([5.5, 4, 4.5], center=false);
    translate([0, 30.800000000000001, 1.6000000000000001]) cube([5.5, 4.4000000000000004, 4.5], center=false);
    translate([0, 39.5, 1.6000000000000001]) cube([5, 18, 2.5], center=false);
    translate([0, 39, -2]) cube([5, 15, 2], center=false);
    translate([7.4500000000000002, 0, 1.6000000000000001]) cube([38.100000000000001, 5.5, 8.5], center=false);
    translate([48, 0, 1.6000000000000001]) cube([17.5, 5, 2.5], center=false);
    translate([67.5, -0.5, 1.6000000000000001]) cube([10.5, 6.5, 5.5], center=false);
    translate([78.5, -0.5, 1.6000000000000001]) cube([10.5, 6.5, 5.5], center=false);
    translate([106.5, 63, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([106.5, 58, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([106.5, 53, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([91.5, 8, 1.6000000000000001]) cube([14.5, 14.5, 2.7999999999999998], center=false);
  }
}

k11c_ref_connectors();
