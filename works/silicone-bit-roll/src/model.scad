include <parameters.scad>
assert(len(bits)>=2 && len(bits)<=80,"invalid bit count");
assert(tooth_h>3,"closed thickness too small for edge fingers");
module slot_transform(p,i){
  near=(row(p)[i][4]+row(p)[i][3]+p)%2==0;
  translate([near?tail_inset:W-tail_inset,yy(p,i),0])rotate([0,0,near?-90:90])children();
}
module clip(p,i){
 b=row(p)[i];slot_transform(p,i)translate([-cw(b)/2,0,panel_t-e])cube([cw(b),b[2],ch(b)-panel_t+e]);
}
module core(p,i,ym=0,extend=0){
 b=row(p)[i];slot_transform(p,i){
 translate([0,ym,cz(b)])rotate([-90,0,0])cylinder(d=bd(b),h=b[2]-2*ym);
 translate([-mouth(b)/2,ym,cz(b)])cube([mouth(b),b[2]-2*ym,ch(b)-cz(b)+extend]);
 }
}
module tooth(seg){
  // widened rounded-off head and root receiving relief; casts as soft silicone
  // and can peel out of a rigid cavity after curing.
  w=seg-tooth_gap;
  for(j=[0:3])hull(){
    zz=[0,1.4,tooth_h-1.8,tooth_h-.7,tooth_h];
    ww=[w-root_relief,w,w,w+snap_extra*2,w-.4];
    translate([-ww[j]/2,0,panel_t+tooth_base+zz[j]-e])
       cube([ww[j],wall,e*2]);
    translate([-ww[j+1]/2,0,panel_t+tooth_base+zz[j+1]-e])
       cube([ww[j+1],wall,e*2]);
  }
}
module edge_rim(p){
    union(){
     translate([0,0,panel_t-e])cube([W,wall,tooth_base+e]);
     for(x0=[0,W-wall])translate([x0,wall,panel_t-e])cube([wall,D-wall,tooth_base+e]);
     // Alternate equally sized fingers between the opposing halves.
     for(i=[0:nx-1])if(i%2==p)
        translate([wall+(i+.5)*sx,0,0])tooth(sx);
     for(i=[0:ny-1])if(i%2==p)
        translate([wall,(i+.5)*sy+wall,0])rotate([0,0,90])tooth(sy);
     for(i=[0:ny-1])if(i%2!=p)
        translate([W-wall,(i+.5)*sy+wall,0])rotate([0,0,-90])translate([0,0,0])tooth(sy);
    }
}
module blank(p){
 union(){cube([W,D,panel_t]);for(i=[0:len(row(p))-1])clip(p,i);edge_rim(p);}
}
module panel(p){
 difference(){blank(p);for(i=[0:len(row(p))-1])core(p,i,-e,e);}
}
module bit(p,i){
 b=row(p)[i];slot_transform(p,i)translate([0,0,cz(b)])rotate([-90,0,0]){
 cylinder(d=cd(b),h=b[1]-7,$fn=6);
 translate([0,0,b[1]-7])cylinder(d1=b[0],d2=b[0]*.4,h=7);
 }
}
module panel_view(p,omit=false){
 color([.08,.55,.46])panel(p);for(i=[0:len(row(p))-1]) if(!omit||i!=2)color(escape(row(p)[i][3])?[.7,.48,.17]:[.65,.68,.72])bit(p,i);
}
module panel_rigid(p){union(){panel(p);for(i=[0:len(row(p))-1])bit(p,i);}}
module inner_rigid(p){union(){difference(){union(){cube([W,D,panel_t]);for(i=[0:len(row(p))-1])clip(p,i);}for(i=[0:len(row(p))-1])core(p,i,-e,e);}for(i=[0:len(row(p))-1])bit(p,i);}}
module fold_B(angle){
    rr=angle>0?L/(angle*PI/180):0;
    ey=angle>0?D+rr*sin(angle):D+L;
    ez=angle>0?panel_t/2+rr*(1-cos(angle)):panel_t/2;
    translate([0,ey,ez])rotate([angle,0,0])mirror([0,1,0])translate([0,-D,-panel_t/2])children();
}

module flat_hinge(){translate([0,D-e,(panel_t-hinge_t)/2])cube([W,L+2*e,hinge_t]);}
module closed_hinge(){color([.16,.7,.57])translate([0,D,closed_t/2])rotate([0,90,0]) rotate_extrude(angle=180,$fn=96)translate([R-hinge_t/2,0])square([hinge_t,W]);}
module layout(){panel_view(0,true);translate([0,2*D+L,0])mirror([0,1,0])panel_view(1);color([.16,.7,.57])flat_hinge();}
module closed(){panel_view(0);translate([0,0,closed_t])mirror([0,0,1])panel_view(1);closed_hinge();}

// Shared mold casts one continuous sheet, two rows and all perimeter fingers.
// The 0.3-mm raised hinge floor sets the 1.2-mm hinge thickness.
module flat_blank(){
 union(){
  blank(0);
  translate([0,Y,0])mirror([0,1,0])blank(1);
  flat_hinge();
 }
}
module flat_cast(){
 union(){
  panel(0);
  translate([0,Y,0])mirror([0,1,0])panel(1);
  flat_hinge();
 }
}
module hinge_floor(){translate([0,D,-e])cube([W,L,(panel_t-hinge_t)/2+e]);}
module mold_tray(){
 union(){
  difference(){
   translate([-mold_wall,-mold_wall,-mold_floor])cube([W+2*mold_wall,Y+2*mold_wall,max_h+mold_floor]);
   cube([W,Y,max_h+e]);
  }
  hinge_floor();
 }
}
module vent(x0,y0,z0){
 translate([x0,y0,z0-e])cylinder(d=1.4,h=max_h+rail_h-z0+2*e,$fn=16);
}
module row_vents(p){
  // C lip and perimeter-finger tips. Vents exit on the upper face.
  for(i=[0:len(row(p))-1], yy=[tail_inset+2,tail_inset+row(p)[i][2]-2],sign=[-1,1])
    slot_transform(p,i)vent(sign*(cw(row(p)[i])+mouth(row(p)[i]))/4,yy-tail_inset,ch(row(p)[i]));
  for(i=[0:nx-1])if(i%2==p)vent(wall+(i+.5)*sx,wall/2,panel_t+tooth_base+tooth_h);
  for(i=[0:ny-1]){
    if(i%2==p)vent(wall/2,(i+.5)*sy+wall,panel_t+tooth_base+tooth_h);
    if(i%2!=p)vent(W-wall/2,(i+.5)*sy+wall,panel_t+tooth_base+tooth_h);
  }
}
module mold_lid(){
 difference(){
  union(){
   difference(){
    translate([insert_clearance,insert_clearance,0])
       cube([W-2*insert_clearance,Y-2*insert_clearance,max_h+rail_h]);
    flat_blank();
    translate([-e,D-e,-2*e])cube([W+2*e,L+2*e,(panel_t-hinge_t)/2+4*e]);
   }
   for(i=[0:len(A)-1])core(0,i,insert_clearance,max_h-ch(A[i])+rail_h);
   translate([0,Y,0])mirror([0,1,0])for(i=[0:len(B)-1])core(1,i,insert_clearance,max_h-ch(B[i])+rail_h);
   // Rectangular stop lip sits on the tray rim.
   difference(){
      translate([-mold_wall,-mold_wall,max_h])cube([W+2*mold_wall,Y+2*mold_wall,rail_h]);
      translate([insert_clearance+e,insert_clearance+e,max_h-e])cube([W-2*insert_clearance-2*e,Y-2*insert_clearance-2*e,rail_h+2*e]);
   }
  }
  row_vents(0);
  translate([0,Y,0])mirror([0,1,0])row_vents(1);
  for(x0=[10:15:W-5])vent(x0,D+L/2,(panel_t+hinge_t)/2);
  // Broad base sheet: extra vent row along each exposed tip region.
  for(x0=[10:15:W-5]){
      vent(x0,D-4,panel_t);
      vent(x0,Y-D+4,panel_t);
  }
 }
}
module assembly(){
 color([.72,.79,.88])mold_tray();
 color([.92,.63,.19])translate([0,0,28])mold_lid();
 translate([W+15,0,-mold_floor])layout();
}
if(target=="tray")translate([mold_wall,mold_wall,mold_floor])mold_tray();
else if(target=="lid")translate([mold_wall,Y+mold_wall,max_h+rail_h])rotate([180,0,0])mold_lid();
else if(target=="cast")flat_cast();
else if(target=="layout")layout();
else if(target=="closed")closed();
else if(target=="closed_inspection"){
 color([.08,.55,.46,.50])panel(0);
 for(i=[0:len(A)-1])color(escape(A[i][3])?[.9,.55,.1]:[.62,.65,.7])bit(0,i);
 translate([0,0,closed_t])mirror([0,0,1]){
  color([.08,.55,.46,.16])panel(1);
  for(i=[0:len(B)-1])color(escape(B[i][3])?[.9,.55,.1]:[.25,.48,.75,.9])bit(1,i);
 }
 closed_hinge();
}
else if(target=="assembly")assembly();
else if(target=="escape_projection_collision") linear_extrude(height=1) union(){
 intersection(){
  projection(cut=false)union()for(i=[0:len(A)-1])if(escape(A[i][3])){clip(0,i);bit(0,i);}
  projection(cut=false)union()for(i=[0:len(B)-1]){clip(1,i);bit(1,i);}
 }
 intersection(){
  projection(cut=false)union()for(i=[0:len(B)-1])if(escape(B[i][3])){clip(1,i);bit(1,i);}
  projection(cut=false)union()for(i=[0:len(A)-1]){clip(0,i);bit(0,i);}
 }
}
else if(target=="mold_collision")intersection(){mold_tray();mold_lid();}
else if(target=="motion_inner")intersection(){inner_rigid(0);fold_B(fold_angle)inner_rigid(1);}
else if(target=="motion_all")intersection(){panel_rigid(0);fold_B(fold_angle)panel_rigid(1);}
else if(target=="collision")intersection(){panel_rigid(0);translate([0,0,closed_t])mirror([0,0,1])panel_rigid(1);}
else layout();
