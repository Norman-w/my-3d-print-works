include <parameters.scad>
assert(len(bits)>=2 && len(bits)<=80,"invalid bit count");
assert(anchor_z>panel_t,"hinge anchor below panel");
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
// Soft shell: continuous rounded-edge low rim, two broad outer latches.
// A has a flexible blind-pocket tab; B has shallow rounded catch ridges.
module xz_round(xc,y0,z0,w,depth,h,r){
 hull()for(dx=[-w/2+r,w/2-r],dz=[r,h-r])
 translate([xc+dx,y0+depth,z0+dz])rotate([90,0,0])cylinder(r=r,h=depth,$fn=28);
}
module latch_tab(xc){
 difference(){
   union(){
     xz_round(xc,-latch_out,panel_t-.15,latch_w,latch_out+.55,closed_t/2-panel_t-.42,.7);
     xz_round(xc,-latch_out,closed_t/2-1.15,latch_w,latch_out-.22,4.65,1.0);
   }
   // Blind pocket from the inside. Outer skin remains 1.2 mm.
   xz_round(xc,-1.35,closed_t/2+.65,8.7,1.6,2.0,.55);
 }
}
module catch_ridge(xc){
 z0=closed_t/2-2.25;
 hull(){
   xz_round(xc,-1.05,z0+.22,6.4,.4,.9,.3);
   xz_round(xc,-.45,z0,7.2,.75,1.35,.4);
 }
}
module smooth_rim(){
  union(){
   // Three smooth uninterrupted walls meeting along a neat seam.
   translate([0,0,panel_t-e])cube([W,wall,rim_top-panel_t+e]);
   for(x0=[0,W-wall])translate([x0,wall,panel_t-e])cube([wall,D-wall,rim_top-panel_t+e]);
   // Full-width raised hinge spine, short leaf attached near the midplane.
   translate([0,D-wall,panel_t-e])cube([W,wall,anchor_z+hinge_t/2-panel_t+e]);
  }
}
module edge_rim(p){
 union(){smooth_rim();for(xc=[W/3,2*W/3])if(p==0)latch_tab(xc);else catch_ridge(xc);}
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
    ez=angle>0?anchor_z+rr*(1-cos(angle)):anchor_z;
    translate([0,ey,ez])rotate([angle,0,0])mirror([0,1,0])translate([0,-D,-anchor_z])children();
}

module flat_hinge(){
 union(){
   translate([0,D-e,anchor_z-hinge_t/2])cube([W,L+2*e,hinge_t]);
   // Gradual thickened roots, same top height, avoid a knife-edge hinge.
   for(side=[0,1])hull(){
     y0=side==0?D-e:D+L-e;
     y1=side==0?D+.85:D+L-.85;
     translate([0,y0,anchor_z-hinge_t])cube([W,2*e,1.5*hinge_t]);
     translate([0,y1,anchor_z-hinge_t/2])cube([W,e,hinge_t]);
   }
 }
}
module flex_hinge(angle){
 if(angle==0)flat_hinge();
 else{
  rr=L/(angle*PI/180);
  translate([0,D,anchor_z+rr])rotate([0,90,0])
    rotate_extrude(angle=angle,$fn=96)translate([rr-hinge_t/2,0])square([hinge_t,W]);
 }
}
module closed_hinge(){color([.16,.7,.57])flex_hinge(180);}
module clip_bit_only(p){
 union(){for(i=[0:len(row(p))-1]){
  difference(){clip(p,i);core(p,i,-e,e);}bit(p,i);
 }}
}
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
module hinge_floor(){
    difference(){
      translate([0,D,-e])cube([W,L,anchor_z-hinge_t/2+e]);
      flat_hinge();
    }
}
module mold_tray(){
 union(){
  difference(){
   translate([-mold_wall,-latch_margin-mold_wall,-mold_floor])
      cube([W+2*mold_wall,Y+2*latch_margin+2*mold_wall,max_h+mold_floor]);
   translate([0,-latch_margin,0])cube([W,Y+2*latch_margin,max_h+e]);
  }
  hinge_floor();
 }
}
module vent(x0,y0,z0){
 translate([x0,y0,z0-e])cylinder(d=1.2,h=max_h+rail_h-z0+2*e,$fn=16);
}
module row_vents(p){
 for(i=[0:len(row(p))-1], yy=[2,row(p)[i][2]-2],sign=[-1,1])
    slot_transform(p,i)vent(sign*(cw(row(p)[i])+mouth(row(p)[i]))/4,yy,ch(row(p)[i]));
 // Continuous rim vent row and two broad latch cavities.
 for(xx=[6:12:W-6]){
   vent(xx,wall/2,rim_top);
   vent(xx,D-wall/2,anchor_z+hinge_t/2);
 }
 for(yy=[6:12:D-6]){
   vent(wall/2,yy,rim_top);
   vent(W-wall/2,yy,rim_top);
 }
 for(xc=[W/3,2*W/3]){
   if(p==0)vent(xc,-latch_out/2,closed_t/2+3.5);
   else vent(xc,-.42,closed_t/2-.9);
 }
}
module mold_lid(){
 difference(){
  union(){
   difference(){
    translate([insert_clearance,-latch_margin+insert_clearance,0])
       cube([W-2*insert_clearance,Y+2*latch_margin-2*insert_clearance,max_h+rail_h]);
    flat_blank();
    translate([-e,D-e,-2*e])cube([W+2*e,L+2*e,anchor_z-hinge_t/2+4*e]);
   }
   for(i=[0:len(A)-1])core(0,i,insert_clearance,max_h-ch(A[i])+rail_h);
   translate([0,Y,0])mirror([0,1,0])for(i=[0:len(B)-1])core(1,i,insert_clearance,max_h-ch(B[i])+rail_h);
   // Rectangular stop lip sits on the tray rim.
   difference(){
      translate([-mold_wall,-latch_margin-mold_wall,max_h])cube([W+2*mold_wall,Y+2*latch_margin+2*mold_wall,rail_h]);
      translate([insert_clearance+e,-latch_margin+insert_clearance+e,max_h-e])cube([W-2*insert_clearance-2*e,Y+2*latch_margin-2*insert_clearance-2*e,rail_h+2*e]);
   }
  }
  row_vents(0);
  translate([0,Y,0])mirror([0,1,0])row_vents(1);
  for(x0=[10:15:W-5])vent(x0,D+L/2,anchor_z+hinge_t/2);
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
if(target=="tray")translate([mold_wall,latch_margin+mold_wall,mold_floor])mold_tray();
else if(target=="lid")translate([mold_wall,Y+latch_margin+mold_wall,max_h+rail_h])rotate([180,0,0])mold_lid();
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
else if(target=="motion_rim_only")intersection(){smooth_rim();fold_B(fold_angle)smooth_rim();}
else if(target=="hinge_clearance")intersection(){flex_hinge(fold_angle);union(){clip_bit_only(0);fold_B(fold_angle)clip_bit_only(1);}}
else if(target=="motion_all")intersection(){panel_rigid(0);fold_B(fold_angle)panel_rigid(1);}
else if(target=="collision")intersection(){panel_rigid(0);translate([0,0,closed_t])mirror([0,0,1])panel_rigid(1);}
else layout();
