// @ndds-shape {"schemaVersion":1,"shapeId":"k11c_ref_connectors_v1","moduleName":"k11c_ref_connectors","units":"mm","frame":{"origin":{"x":0,"y":0,"z":0},"xAxis":{"x":1,"y":0,"z":0},"yAxis":{"x":0,"y":1,"z":0},"zAxis":{"x":0,"y":0,"z":1}},"producerVersion":"ndds-shape-emitter/1.1","provenance":{"role":"reference-only","source":"docs/board-reference.json"},"definition":{"kind":"boolean","operation":"union","operands":[{"kind":"box","origin":{"x":7,"y":-3,"z":1.6},"width":9.2,"depth":16,"height":11},{"kind":"box","origin":{"x":20.3,"y":-1.8,"z":1.6},"width":9,"depth":14.8,"height":3.3},{"kind":"box","origin":{"x":34.9,"y":-2.5,"z":1.6},"width":6,"depth":15.5,"height":5.5},{"kind":"box","origin":{"x":47.2,"y":-1.5,"z":1.6},"width":15,"depth":14.5,"height":6},{"kind":"box","origin":{"x":68.5,"y":-3.5,"z":1.6},"width":14,"depth":16.5,"height":16},{"kind":"box","origin":{"x":85.5,"y":-2.5,"z":1.6},"width":16,"depth":15.5,"height":13.8},{"kind":"box","origin":{"x":0,"y":51.5,"z":1.6},"width":13,"depth":14,"height":2.6},{"kind":"box","origin":{"x":0,"y":17.5,"z":1.6},"width":5,"depth":18,"height":2.5},{"kind":"box","origin":{"x":0,"y":21,"z":-2},"width":5,"depth":15,"height":2},{"kind":"box","origin":{"x":7.5,"y":69.5,"z":1.6},"width":38,"depth":5.5,"height":8.5},{"kind":"box","origin":{"x":48,"y":70,"z":1.6},"width":17.5,"depth":5,"height":2.5},{"kind":"box","origin":{"x":67.5,"y":69,"z":1.6},"width":10.5,"depth":6.5,"height":5.5},{"kind":"box","origin":{"x":78.5,"y":69,"z":1.6},"width":10.5,"depth":6.5,"height":5.5},{"kind":"box","origin":{"x":106.5,"y":9,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":106.5,"y":14,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":106.5,"y":19,"z":1.6},"width":4.5,"depth":3,"height":3},{"kind":"box","origin":{"x":91.5,"y":52.5,"z":1.6},"width":14.5,"depth":14.5,"height":2.8}]},"fingerprint":"10e5738c798375bea00d718ee49327f86b4b4a7e36b5f7f1dee907f487ae297e"}
module k11c_ref_connectors() {
  union() {
    translate([7, -3, 1.6000000000000001]) cube([9.1999999999999993, 16, 11], center=false);
    translate([20.300000000000001, -1.8, 1.6000000000000001]) cube([9, 14.800000000000001, 3.2999999999999998], center=false);
    translate([34.899999999999999, -2.5, 1.6000000000000001]) cube([6, 15.5, 5.5], center=false);
    translate([47.200000000000003, -1.5, 1.6000000000000001]) cube([15, 14.5, 6], center=false);
    translate([68.5, -3.5, 1.6000000000000001]) cube([14, 16.5, 16], center=false);
    translate([85.5, -2.5, 1.6000000000000001]) cube([16, 15.5, 13.800000000000001], center=false);
    translate([0, 51.5, 1.6000000000000001]) cube([13, 14, 2.6000000000000001], center=false);
    translate([0, 17.5, 1.6000000000000001]) cube([5, 18, 2.5], center=false);
    translate([0, 21, -2]) cube([5, 15, 2], center=false);
    translate([7.5, 69.5, 1.6000000000000001]) cube([38, 5.5, 8.5], center=false);
    translate([48, 70, 1.6000000000000001]) cube([17.5, 5, 2.5], center=false);
    translate([67.5, 69, 1.6000000000000001]) cube([10.5, 6.5, 5.5], center=false);
    translate([78.5, 69, 1.6000000000000001]) cube([10.5, 6.5, 5.5], center=false);
    translate([106.5, 9, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([106.5, 14, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([106.5, 19, 1.6000000000000001]) cube([4.5, 3, 3], center=false);
    translate([91.5, 52.5, 1.6000000000000001]) cube([14.5, 14.5, 2.7999999999999998], center=false);
  }
}

k11c_ref_connectors();
