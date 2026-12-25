// @ndds-shape {"schemaVersion":1,"shapeId":"k11c_ref_fasteners_v12","moduleName":"k11c_ref_fasteners","units":"mm","frame":{"origin":{"x":0,"y":0,"z":0},"xAxis":{"x":1,"y":0,"z":0},"yAxis":{"x":0,"y":1,"z":0},"zAxis":{"x":0,"y":0,"z":1}},"producerVersion":"ndds-shape-emitter/1.1","provenance":{"note":"Representative cup-head self-tapping screw (shaft drawn cleared to pilot bore for intersection check).","role":"reference-only","source":"params/enclosure-params.json"},"definition":{"kind":"boolean","operation":"union","operands":[{"kind":"cylinder","origin":{"x":-9.2,"y":1.4,"z":-6.9},"radius":2.75,"height":3,"facets":28},{"kind":"cylinder","origin":{"x":-9.2,"y":1.4,"z":-3.7},"radius":1.2,"height":15.8,"facets":24},{"kind":"cylinder","origin":{"x":119.2,"y":1.4,"z":-6.9},"radius":2.75,"height":3,"facets":28},{"kind":"cylinder","origin":{"x":119.2,"y":1.4,"z":-3.7},"radius":1.2,"height":15.8,"facets":24},{"kind":"cylinder","origin":{"x":-9.2,"y":73.6,"z":-6.9},"radius":2.75,"height":3,"facets":28},{"kind":"cylinder","origin":{"x":-9.2,"y":73.6,"z":-3.7},"radius":1.2,"height":15.8,"facets":24},{"kind":"cylinder","origin":{"x":119.2,"y":73.6,"z":-6.9},"radius":2.75,"height":3,"facets":28},{"kind":"cylinder","origin":{"x":119.2,"y":73.6,"z":-3.7},"radius":1.2,"height":15.8,"facets":24}]},"fingerprint":"3780eeb1acd55cff8ff85f9089143941cd3b6b4bc20d8f1a091bdef74f83e289"}
module k11c_ref_fasteners() {
  union() {
    translate([-9.1999999999999993, 1.3999999999999999, -6.9000000000000004]) cylinder(h=3, r=2.75, center=false, $fn=28);
    translate([-9.1999999999999993, 1.3999999999999999, -3.7000000000000002]) cylinder(h=15.800000000000001, r=1.2, center=false, $fn=24);
    translate([119.2, 1.3999999999999999, -6.9000000000000004]) cylinder(h=3, r=2.75, center=false, $fn=28);
    translate([119.2, 1.3999999999999999, -3.7000000000000002]) cylinder(h=15.800000000000001, r=1.2, center=false, $fn=24);
    translate([-9.1999999999999993, 73.599999999999994, -6.9000000000000004]) cylinder(h=3, r=2.75, center=false, $fn=28);
    translate([-9.1999999999999993, 73.599999999999994, -3.7000000000000002]) cylinder(h=15.800000000000001, r=1.2, center=false, $fn=24);
    translate([119.2, 73.599999999999994, -6.9000000000000004]) cylinder(h=3, r=2.75, center=false, $fn=28);
    translate([119.2, 73.599999999999994, -3.7000000000000002]) cylinder(h=15.800000000000001, r=1.2, center=false, $fn=24);
  }
}

k11c_ref_fasteners();
