// SpinLite - corpo unico piatto che si aggancia direttamente al launcher.
// OpenSCAD, millimetri. Licenza MIT.
//
// Non serve la base LaunchLab: sensore e tasto di presenza stanno in un vassoio
// che entra nel fondo da sotto, le clip sono due pezzi stampati a parte. La geometria e' disegnata qui da zero.
// Dal progetto Beyblade-Dragoon-RPM di Luciandraw (modelli CC BY-NC-SA, non
// inclusi e non copiati) vengono solo idee e quote funzionali, cioe' la
// posizione reciproca di clip, sensore e pistoncino del launcher.
//
// Sistema di riferimento: X di traverso, Y lungo il launcher, Z verso l'alto.
//
// Disposizione lungo Y:
//   dietro  SuperMini (USB-C nella parete posteriore), interruttore sul fianco +X
//   centro  QRE1113 e tasto di presenza nel fondo, clip ai lati
//   davanti TP4056 di traverso (USB-C sul fianco +X), poi LiPo
// Montaggio: docs/scatola-piatta.md
//
// Due versioni della batteria, stesso corpo, stesso vassoio, stesse clip:
//   batteria = "lipo"   LiPo 502030 nel vano davanti (versione definitiva)
//   batteria = "18650"  portapile 18650 in una culla avvitata sopra il coperchio
//                       (provvisoria: il TP4056 di serie carica a 1 A, giusto per una 18650)
// spinlite_flat_18650.scad imposta la seconda.

// ---- Cosa generare: "body", "lid", "tray", "clips", "button", "pod" (culla 18650), "plate" (tutti), "assembly",
//      "prova" (solo la zona centrale, per provare aggancio, sensore e tasto con poco filamento) ----
// ("mounted_lid", "mounted_clip" e "check_*" servono solo per i controlli)
part = "plate";
batteria = "lipo";  // "lipo" | "18650"
clip_angle = 0;     // per "mounted_clip": rotazione attorno al perno, in gradi

// ---- Interfaccia con il launcher (quote funzionali: non cambiare senza provare) ----
body_z    = 6.65;   // faccia inferiore del corpo
band_z    = 5.65;   // fascia centrale, entra nell'incavo del launcher
band_x    = 8.9;    // mezza larghezza della fascia
band_y    = [-1, 19];
tray_x    = 8.2;    // mezza larghezza della parte del vassoio dentro il corpo
tray_top  = 8.45;   // cima delle sponde del vassoio: resta sotto il ponticello che ferma il tasto
sensor_y  = 5.44;   // centro del QRE1113
sensor_face_z = 5.19; // faccia del QRE1113
sensor_win = [4.6, 3.6]; // finestra nel fondo: x, y
button_y  = 13.05;  // centro del pistoncino
rear_len  = 30;     // dal centro del pistoncino al bordo del launcher lato corda: il retro va a filo (misurato da Mirko)
back_y    = button_y - rear_len; // parete posteriore, lato corda
button_tip_z = 5.40; // punta del cappuccio del tasto
button_hole = 4.3;  // foro nel fondo per il cappuccio
hinge_y   = [9.3, 16.7];  // blocchi delle cerniere
hinge_x   = [16, 18.9];
hinge_top = 10.3;
clip_y    = 13.14;  // centro delle clip lungo Y
clip_gap  = 8.0;    // distanza interna tra i bracci della clip
clip_arm  = 2.0;    // spessore dei bracci
pivot     = [17.7, 11.7]; // asse delle clip: x, z
// Perno chiuso: l'aletta del coperchio e' piu' lunga del blocco della cerniera.
// Sotto di essa un tacco scende oltre il perno e un appoggio gli sta sopra: col
// coperchio avvitato il perno e' chiuso tra blocco, aletta, tacco e parete del
// corpo. La clip ruota ma non si sfila e non balla.
hinge_cap = true;
cap_gap   = 0.2;   // aria attorno al perno

// ---- Pareti e viti ----
wall      = 1.6;
floor_t   = 1.0;
lid_t     = 1.6;
lip_h     = 1.1;
lip_t     = 1.2;
clearance = 0.2;
eps       = 0.05;
m2_pilot  = 1.7;
m2_clear  = 2.3;
// Sedi filettate M2 in ottone, inserite a caldo nelle colonnine: la vite del
// coperchio filetta nel metallo e non nella plastica. Misura le tue e correggi.
inserts      = true;
insert_hole  = 3.2;  // foro per la sede (di solito un po' meno del diametro esterno zigrinato)
insert_depth = 4.5;  // profondita' del foro: lunghezza della sede + 0,5 mm
screw_len    = 6;    // viti del coperchio (M2x6): la punta deve restare nel foro sotto la sede
post_d    = inserts ? 6 : 5;
// colonnine del coperchio, [x, y]: davanti, sul fianco +X c'e' l'interruttore e sul -X la USB-C della SuperMini
posts = [[-14.5, -5], [14.5, -5], [13.0, 21.8], [-13.0, 21.8], [-14.5, 59.3],
         [15.8, 71.2], [-15.8, 71.2], [13.6, 82.5], [-13.6, 82.5]];

// ---- Componenti (misura i tuoi e correggi) ----
fit       = 0.4;
// QRE1113 su breakout: lato lungo di traverso, sensore al centro
qre_pcb   = [14, 9, 1.4];   // x, y, spessore (misurato: 1,4)
qre_h     = 1.7;            // altezza del sensore sotto il PCB (misurato: 3,1 in tutto)
// Tasto SMD 6x6, sul fondo con il cappuccio verso il launcher
tact_body = [6.4, 6.1, 1.8]; // corpo senza cappuccio e senza piedini (misurato): x lungo i piedini, y, altezza
tact_h    = 3.0;            // altezza totale, cappuccio compreso (misurato)
tact_legs = 8.0;
// ESP32-C3 SuperMini
sm_l = 22.5; sm_w = 18; sm_pcb = 1.0;
sm_usb = [9.0, 3.3]; sm_usb_out = 0.6;
sm_rail = 1.0;              // aria sotto la scheda
sm_top_h = 3.6;
// TP4056 con USB-C (misurato: 27,9 mm sulle due sporgenze del lato piazzole, 27 al centro;
// scheda 0,7 mm, 4,1 con la USB)
tp_l = 27.9; tp_w = 17.2; tp_pcb = 0.7;
tp_usb = [9.0, 3.4]; tp_usb_out = 0.6;
tp_rail = 0.9;              // rialzo sotto la scheda: porta la USB al centro del foro
// LiPo 502030
lipo = [20, 30, 5];         // x, y, z
lipo_foam = 0.5;
// Portapile 18650 YENLAO, aperto sopra, fili che escono dalle feritoie sotto le estremita'
h18      = [21, 76, 21];    // x, y, z (misure del venditore: controlla le tue)
h18_slot = [8.3, 3, 1.7];   // feritoie sotto: larghezza, lunghezza, distanza dal bordo (misurate)
h18_fit  = 0.4;             // gioco totale nella culla
// Culla del portapile, avvitata sopra il coperchio con le sue viti
pod_y0    = 21.5;           // inizio della culla: dopo la finestra dell'OLED e il cappuccio
pod_wall  = 1.6;
pod_floor = 3.2;            // fondo della culla: ci sta il canale del filo posteriore
pod_cb    = 2.0;            // incasso delle teste delle viti
pod_wire  = [2.5, 2.0];     // canale del filo posteriore: larghezza, profondita'
pod_wire_x = 4;             // posizione del canale, fuori dal foro centrale del portapile
pod_hole  = [9, 4];         // foro dei fili, nella culla e nel coperchio

// Interruttore SS12F15 (corsa e fori stimati, da misurare)
sf_plate = [19.5, 6.1]; sf_body = [10.5, 6.1, 5.3]; sf_pins = 1.5;
sf_lever = [3.0, 2.5, 4.0]; sf_travel = 3.5; sf_pitch = 15; sf_hole = 2.3;
sf_y     = 40.5;  // fianco +X, accanto alla SuperMini
usb_hole = [9.8, 3.9];
usb_pocket = [13, 0.8];

// OLED 128x32 da 0,91": sotto il coperchio, sopra il vassoio. Non alza il corpo.
oled      = true;
oled_pcb  = [11.8, 37.8, 1.0]; // x, y, spessore (misurato)
oled_glass = [11.5, 30, 1.9];  // vetro: x, y, spessore (misurato: 2,9 col PCB)
oled_win  = [6.5, 23];         // area visibile: x, y
oled_win_dy = 0;               // scostamento dell'area visibile dal centro del PCB (misura il tuo)
oled_y0   = -10;               // bordo del PCB dal lato dei pin: sopra il vano posteriore e il vassoio, la cornice finisce prima della SuperMini
oled_fit  = 0.3;               // gioco sulla larghezza
oled_pocket_l = 38.2;          // lunghezza interna della cornice (PCB 37,8: alla prima stampa entrava stretto)
oled_rib  = [1.0, 3.5];        // nervature fuori dalla cornice: spessore, sporgenza sotto il coperchio
oled_ring = oled_glass[2] + oled_pcb[2]; // cornice sotto il coperchio: arriva al fondo del PCB
oled_lip_o = 0.5;              // dentino sotto il PCB: con 1 mm di spessore 0,6 non lascerebbe ruotare il PCB
// Tasto esterno, in parallelo al BOOT (GPIO9): stesso tasto SMD della presenza + cappuccio stampato
btn       = true;
btn_x     = -11;
btn_y     = 13;
btn_d     = 4.0;   // gambo del cappuccio
btn_hole  = 4.4;
btn_flange = 6.5;  // flangia sotto il coperchio: il cappuccio non puo' uscire
btn_out   = 1.0;   // quanto sporge dal coperchio
btn_gap   = 0.3;   // aria tra flangia del cappuccio e tasto a riposo: assorbe gli errori di stampa e un tasto non del tutto in sede
// Zone sottili del coperchio: fanno passare la luce dei LED con filamento chiaro
led_t     = 0.6;   // spessore residuo
led_zones = [[-15.5, 1.5, 31.4, 36.4], [-15.5, 1.5, 42.4, 47.4], [-10.8, 1.5, 36.4, 42.4], // LED della SuperMini (di traverso)
             [-9, 10.5, 54.7, 67.2]];                                               // LED del TP4056
// Ritenzione dei componenti senza colla: tutto rigido, niente parti che flettono
// (sotto l'OLED restano circa 3 mm: un dente a scatto cosi' corto si spezzerebbe).
crush_i = 0.15;    // costoline a schiacciamento: quanto invadono la sede (0 = disattivate)
lip_o   = 0.6;     // dentini fissi: sporgenza sopra il bordo del componente
lip_th  = 0.8;     // spessore del dentino
lip_gap = 0.15;    // aria tra dentino e faccia superiore del componente
bridge_h = 1.35;   // spessore del ponticello che ferma il tasto di presenza
// Giochi e spezzone di prova
tray_gap  = 0.25;  // per lato, tra vassoio e apertura nel corpo
coupon_y  = [-6.5, 24.5];

$fn = 40;

// ---------------------------------------------------------------------------
// Quote derivate
// ---------------------------------------------------------------------------
z_floor   = body_z + floor_t;          // piano interno
z_plate   = band_z + 0.95;             // cima del fondo nella zona del sensore
z_lid     = 14.4;                      // appoggio del coperchio
tray_y0   = band_y[0] + 0.7;
tray_y1   = band_y[1] - 0.7;
z_top     = z_lid + lid_t;
tact_cap_l = tact_h - tact_body[2];
z_tact    = button_tip_z + tact_cap_l; // base del corpo del tasto
z_qre_pcb = sensor_face_z + qre_h;     // faccia inferiore del PCB del QRE

// SuperMini di traverso davanti alle clip, USB-C nel fianco -X: lungo X sm_l, lungo Y sm_w
sm_x0  = -19 + wall + 0.2; sm_x1 = sm_x0 + sm_l;
sm_y0  = 30.4; sm_y1 = sm_y0 + sm_w; sm_yc = (sm_y0 + sm_y1) / 2;
z_sm   = z_floor + sm_rail;
z_sm_usb = z_sm + sm_pcb + sm_usb[1] / 2;

tp_y0  = 50.7; tp_y1 = tp_y0 + tp_w;
tp_x1  = 19 - wall - 0.2; tp_x0 = tp_x1 - tp_l;
z_tp     = z_floor + tp_rail;
z_tp_usb = z_tp + tp_pcb + tp_usb[1] / 2;

lipo_y0 = tp_y1 + 2.0; lipo_y1 = lipo_y0 + lipo[1];
sf_z   = z_floor + 0.2 + sf_plate[1] / 2;
sf_slot = [sf_lever[0] + sf_travel + 0.6, sf_lever[1] + 0.6];

oled_y    = oled_y0 + oled_pcb[1] / 2;
pod       = batteria == "18650";
pod_iw    = h18[0] + h18_fit; pod_il = h18[1] + h18_fit;
pod_y1    = pod_y0 + pod_il + 2 * pod_wall;
h18_y0    = pod_y0 + pod_wall + h18_fit / 2;  // retro del portapile
z_h18     = z_top + pod_floor;                // fondo del portapile
pod_posts = [for (p = posts) if (p[1] > pod_y0 + 3) p]; // viti che passano anche dalla culla
pod_hole_y = h18_y0 + h18[1] - h18_slot[2] - h18_slot[1] / 2; // sotto la feritoia davanti
z_oled    = z_lid - oled_glass[2] - oled_pcb[2]; // faccia inferiore del PCB dell'OLED
z_btn     = z_lid - 1.0;                         // faccia inferiore della flangia del cappuccio
z_btn_tact = z_btn - tact_h - btn_gap;           // base del tasto esterno

assert(!oled || z_oled >= z_tact + tact_body[2] + 2.5, "manca lo spazio per i fili sotto l'OLED");
assert(!oled || oled_y + oled_pocket_l / 2 + 1.2 < sm_y0 - fit / 2, "OLED troppo lungo: la cornice arriva sopra la SuperMini");
assert(!oled || oled_y - oled_pocket_l / 2 - 1.2 > back_y + wall, "OLED contro la parete posteriore");
assert(!oled || oled_pocket_l > oled_pcb[1], "cornice dell'OLED piu' corta del PCB");
assert(z_tact + tact_body[2] + lip_gap + bridge_h <= z_lid - (oled ? oled_ring : 0) - 0.8, "ponticello del tasto: non resta posto per i fili sotto l'OLED");
assert(!btn || z_tact + tact_body[2] + lip_gap + bridge_h <= z_btn_tact - 0.15, "ponticello del tasto contro il tasto esterno");
assert(tray_top < z_tact + tact_body[2] + lip_gap, "sponde del vassoio contro il ponticello");
assert(z_qre_pcb + qre_pcb[2] < z_tact + tact_body[2] + lip_gap, "PCB del QRE contro il ponticello");
assert(!btn || btn_x + btn_flange / 2 <= -oled_pcb[0] / 2 - oled_fit / 2 - 1.2 - 0.2, "cappuccio contro la cornice dell'OLED");
assert(!btn || z_btn_tact > z_floor, "tasto esterno troppo alto");

assert(z_tact >= z_plate - 0.45, "cappuccio del tasto troppo corto: il fondo resta troppo sottile");
assert(z_tact <= z_plate + 0.01, "cappuccio del tasto troppo lungo: la punta supera la quota prevista");
assert(z_qre_pcb >= z_plate, "sensore troppo basso per il fondo");
assert(sensor_y + qre_pcb[1] / 2 <= button_y - tact_body[1] / 2, "PCB del QRE contro il tasto: misura il tuo");
assert(sf_z + sf_plate[1] / 2 < z_lid - 0.3, "interruttore troppo alto");
assert(lipo_y1 + 0.3 < front_y - wall, "LiPo troppo lunga");
assert(batteria == "lipo" || batteria == "18650", "batteria: lipo o 18650");
assert(!pod || pod_y1 <= front_y, "portapile troppo lungo per il coperchio");
assert(!pod || !oled || oled_y + oled_win_dy + oled_win[1] / 2 + 0.5 <= pod_y0, "la culla copre la finestra dell'OLED");
assert(!pod || !btn || btn_y + btn_d / 2 + 1 <= pod_y0, "la culla copre il cappuccio");
assert(!pod || screw_len - (pod_floor - pod_cb) - lid_t >= 3, "viti della culla: meno di 3 mm nel filetto");
assert(!pod || len(pod_posts) >= 4, "culla tenuta da meno di 4 viti");
assert(!pod || pod_wire_x - pod_wire[0] / 2 > 2.6, "canale del filo sul foro centrale del portapile");
assert(tp_x0 > -19 + wall, "TP4056 troppo lungo");
assert(!inserts || insert_hole <= post_d - 2.4, "colonnina troppo sottile attorno alla sede");
// il componente si infila di sbieco sotto il dentino e ruota attorno allo spigolo opposto:
// lo spigolo superiore deve passare sotto il dentino
assert(sqrt(pow(qre_pcb[2], 2) + pow(lip_o, 2)) <= qre_pcb[2] + lip_gap, "QRE1113: il dentino non lascia ruotare il PCB");
assert(sqrt(pow(tact_body[2], 2) + pow(lip_o, 2)) <= tact_body[2] + lip_gap, "tasto: il dentino non lascia ruotare il tasto");
assert(!oled || sqrt(pow(oled_pcb[2], 2) + pow(oled_lip_o, 2)) <= oled_pcb[2] + lip_gap, "OLED: il dentino non lascia ruotare il PCB");
assert(!inserts || z_lid - (screw_len - lid_t) - 1.5 > z_floor - floor_t + 0.4, "vite troppo lunga: buca il fondo");

// ---------------------------------------------------------------------------
// Pianta
// ---------------------------------------------------------------------------
front_y = 102;  // punta del corpo, verso il fondo del launcher
half = [[back_y, 18], [back_y + 1, 19], [0.5, 19], [2.5, 16], [21.5, 16], [26, 18.3], [30, 19], [71.5, 19], [77.5, 18.2], [83.5, 17.2], [89.5, 16], [95.5, 11.9], [front_y, 11.9]];

module outline() {
    r = [for (p = half) [p[1], p[0]]];
    l = [for (i = [len(half) - 1 : -1 : 0]) [-half[i][1], half[i][0]]];
    polygon(concat(r, l));
}

module prism(z0, z1) translate([0, 0, z0]) linear_extrude(z1 - z0) children();

// ---------------------------------------------------------------------------
// Corpo
// ---------------------------------------------------------------------------
module hinge_blocks() {
    for (s = [-1, 1]) translate([s > 0 ? hinge_x[0] - eps : -hinge_x[1], hinge_y[0], body_z])
        cube([hinge_x[1] - hinge_x[0] + eps, hinge_y[1] - hinge_y[0], hinge_top - body_z]);
}


// Sotto l'aletta (lato +X): appoggio sopra il perno e tacco oltre il perno, fino
// sotto il suo centro. Il perno e' ovale: alto 2,4 mm, largo 2, e girando arriva
// a 1,2 mm dall'asse in ogni direzione.
module hinge_cap() {
    r = 1.2 + cap_gap;                       // raggio massimo del perno, piu' l'aria
    x1 = 15 + 6;                             // fine dell'aletta
    // appoggio sopra
    translate([pivot[0] - 1.2, hinge_y[0], pivot[1] + r]) cube([x1 - pivot[0] + 1.2, hinge_y[1] - hinge_y[0], z_lid - pivot[1] - r + eps]);
    // tacco esterno
    translate([pivot[0] + r, hinge_y[0], hinge_top + 0.3]) cube([x1 - pivot[0] - r, hinge_y[1] - hinge_y[0], z_lid - hinge_top - 0.3 + eps]);
}

module post_positions() for (p = posts) translate([p[0], p[1], 0]) children();

// Costolina a schiacciamento: nervatura verticale sulla faccia di una sponda (punto p in XY),
// sporge verso d (versore in XY) di gap + crush_i, cioe' invade la sede di crush_i.
// Il componente entra a pressione schiacciandola un poco e resta fermo; si toglie tirando.
// In cima si assottiglia: fa da invito.
// Con down = true l'invito e' in basso, per un pezzo che entra da sotto; lead e' la sua altezza.
module crush(p, d, gap, z0, z1, down = false, lead = 0.6) {
    if (crush_i > 0) {
        r = 0.4; sp = gap + crush_i; rt = max(0.05, r - sp);
        translate([p[0] + d[0] * (sp - r), p[1] + d[1] * (sp - r), z0]) {
            if (down) {
                cylinder(r1 = rt, r2 = r, h = lead, $fn = 16);
                translate([0, 0, lead - eps]) cylinder(r = r, h = z1 - z0 - lead + eps, $fn = 16);
            } else {
                cylinder(r = r, h = z1 - z0 - lead + eps, $fn = 16);
                translate([0, 0, z1 - z0 - lead]) cylinder(r1 = r, r2 = rt, h = lead, $fn = 16);
            }
        }
    }
}

// Incastro dell'OLED nella cornice del coperchio. Col coperchio montato l'OLED pende verso
// il basso. Sul lato corto opposto ai pin una linguetta scende dalla cornice e passa sotto
// il PCB con un dentino; le costoline sui lati lunghi e sul lato dei pin lo spingono verso
// il dentino. Si monta infilando prima il lato senza pin sopra il dentino, poi si spinge
// dentro il lato dei pin. La cornice tocca il PCB per il suo spessore (1 mm), quindi
// l'invito delle costoline e' corto.
module oled_lock() {
    w = oled_pcb[0] + oled_fit; l = oled_pocket_l;
    zb = z_lid - oled_ring;
    for (sx = [-1, 1], dy = [-10, 10]) crush([sx * w / 2, oled_y + dy], [-sx, 0], oled_fit / 2, zb, z_lid, true, 0.3);
    for (x = [-4, 4]) crush([x, oled_y - l / 2], [0, 1], (l - oled_pcb[1]) / 2, zb, z_lid, true, 0.3);
    lz = z_oled - lip_gap;                   // faccia superiore del dentino, sotto il PCB
    translate([-4, oled_y + l / 2, lz - lip_th]) cube([8, 1.2, zb - lz + lip_th + eps]);
    translate([-4, oled_y + l / 2 - oled_lip_o, lz - lip_th]) cube([8, oled_lip_o + eps, lip_th]);
}

// Nervature di rinforzo della cornice dell'OLED: fazzoletti triangolari sui lati lunghi,
// dalla base della cornice al coperchio. Le pareti da 1,2 mm, libere in basso, flettevano
// verso l'esterno (soprattutto in PETG) e il coperchio attorno alla finestra cedeva.
// Sul lato -X saltano la zona del cappuccio del tasto esterno.
module oled_ribs() {
    w = oled_pcb[0] + oled_fit; l = oled_pocket_l;
    x0 = w / 2 + 1.2 - eps;                  // faccia esterna della parete
    zb = z_lid - oled_ring;
    for (sx = [-1, 1], k = [-2 : 2]) {
        y = oled_y + k * (l - 4) / 4;
        if (!(sx < 0 && btn && abs(y - btn_y) < btn_flange / 2 + 1.5 + oled_rib[0] / 2))
            translate([sx * x0, y - oled_rib[0] / 2, 0]) rotate([90, 0, 0]) mirror([0, 0, 1])
                linear_extrude(oled_rib[0])
                    polygon([[0, zb], [0, z_lid + eps], [sx * oled_rib[1], z_lid + eps]]);
    }
}

// Ponticello che ferma il tasto di presenza. Il pistoncino spinge il tasto dal basso:
// davanti lo tiene il dentino del vassoio, dietro non c'e' posto per un altro dentino
// (c'e' il PCB del QRE). Il ponticello attraversa l'apertura del vassoio, nel corpo, e si
// ferma lip_gap sopra il bordo posteriore del tasto e sopra il PCB del QRE. Tasto e QRE
// si montano nel vassoio fuori dal corpo; il vassoio sale da sotto e il tasto arriva
// sotto il ponticello. (Nel coperchio non si puo': sotto l'OLED bloccherebbe l'OLED.)
// Stretto in Y tra il dentino del QRE e i piedini posteriori del tasto; basso abbastanza
// da passare sotto il tasto esterno. Le estremita' scendono fino al fondo, oltre il collare.
module tact_bridge() {
    y0 = sensor_y + 3 + 0.15;                // dopo la battuta col dentino del QRE (lato +X)
    y1 = button_y - tact_body[1] / 2 + 0.35; // prima dei piedini posteriori del tasto
    zb = z_tact + tact_body[2] + lip_gap;    // faccia inferiore, sopra il tasto
    ox = tray_x + tray_gap;                  // faccia interna del collare
    translate([-ox - 1, y0, zb]) cube([2 * ox + 2, y1 - y0, bridge_h]);
    for (s = [-1, 1]) translate([s > 0 ? ox : -ox - 1, y0, z_floor - eps]) cube([1, y1 - y0, zb - z_floor + eps]);
}

// Incastro del vassoio: un collare attorno all'apertura del fondo porta il contatto da 1 mm
// (il fondo) a circa 2 mm, e sulle sue facce interne le costoline tengono il vassoio a
// pressione. La fascia del vassoio fa da battuta contro il fondo. Si toglie spingendo da dentro.
module tray_lock() {
    ox = tray_x + tray_gap; y0 = tray_y0 - tray_gap; y1 = tray_y1 + tray_gap;
    difference() {
        translate([-ox - 1, y0 - 1, z_floor - eps]) cube([2 * ox + 2, y1 - y0 + 2, tray_top - z_floor + eps]);
        translate([-ox, y0, z_floor - 1]) cube([2 * ox, y1 - y0, tray_top - z_floor + 2]);
    }
    for (sx = [-1, 1], y = [tray_y0 + 3, tray_y1 - 3])
        crush([sx * ox, y], [-sx, 0], tray_gap, body_z, tray_top, true);
    for (sy = [0, 1], x = [-4, 4])
        crush([x, sy == 0 ? y0 : y1], [0, sy == 0 ? 1 : -1], tray_gap, body_z, tray_top, true);
}

module supports() {
    // binari e battute della SuperMini, di traverso
    for (y = [sm_y0 + 0.5, sm_y1 - 1.5]) translate([sm_x0 + 1, y, z_floor - eps]) cube([sm_l - 2, 1, sm_rail + eps]);
    for (y = [sm_y0 - fit / 2 - 1, sm_y1 + fit / 2]) translate([sm_x0, y, z_floor - eps]) cube([sm_l, 1, sm_rail + sm_pcb + 0.5]);
    translate([sm_x1 + fit / 2, sm_y0 - fit / 2 - 1, z_floor - eps]) cube([1, sm_w + fit + 2, sm_rail + sm_pcb + 0.5]);
    // TP4056: rialzi sotto i bordi lunghi (lontani dalle piazzole alle due estremita'),
    // guide ai lati e battute agli angoli del lato piazzole, dove la scheda ha le sporgenze
    tp_g = tp_rail + tp_pcb + 0.5;
    for (y = [tp_y0 + 0.3, tp_y1 - 1.3]) translate([tp_x0 + 4, y, z_floor - eps]) cube([tp_l - 8, 1, tp_rail + eps]);
    for (y = [tp_y0 - fit / 2 - 1.2, tp_y1 + fit / 2])
        translate([tp_x0, y, z_floor - eps]) cube([tp_l - 8, 1.2, tp_g]);
    for (y = [tp_y0 - fit / 2 - 1.2, tp_y1 - 2]) translate([tp_x0 - fit / 2 - 1.2, y, z_floor - eps]) cube([1.2, 2 + fit / 2 + 1.2, tp_g]);
    // costoline: due per guida, una per battuta (spingono la USB-C verso il foro)
    for (x = [tp_x0 + 5, tp_x0 + tp_l - 11]) {
        crush([x, tp_y0 - fit / 2], [0, 1], fit / 2, z_floor - eps, z_floor + tp_g);
        crush([x, tp_y1 + fit / 2], [0, -1], fit / 2, z_floor - eps, z_floor + tp_g);
    }
    for (y = [tp_y0 + 1, tp_y1 - 1]) crush([tp_x0 - fit / 2, y], [1, 0], fit / 2, z_floor - eps, z_floor + tp_g);
    // guide della LiPo
    for (s = [-1, 1]) translate([s > 0 ? lipo[0] / 2 + fit / 2 : -lipo[0] / 2 - fit / 2 - 1.2, lipo_y0 + 4, z_floor - eps])
        cube([1.2, lipo[1] - 8, 2]);
    // colonnine del coperchio
    post_positions() translate([0, 0, z_floor - eps]) cylinder(d = post_d, h = z_lid - z_floor + eps);
    // torretta del tasto esterno: regge la spinta del dito, i piedini restano liberi lungo Y
    if (btn) translate([-14.5, btn_y - 2.5, z_floor - eps]) cube([5.9, 5, z_btn_tact - z_floor + eps]);
    if (btn) btn_guides();
}

// Guide del tasto esterno. Sul -X fa da sponda la parete del corpo; sul +X una sponda
// sostenuta dalla torretta con uno smusso, perche' sotto passa il vassoio; sui lati Y
// due colonnine tra i piedini.
module btn_guides() {
    // qui il tasto e' ruotato di 90 gradi: piedini lungo Y
    tx = tact_body[1] / 2 + 0.15; ty = tact_body[0] / 2 + 0.15;
    zt = z_btn_tact + tact_body[2] - 0.6;   // cima delle guide
    wx = -16 + wall;                         // faccia interna della parete, qui
    x1 = -14.5 + 5.9;                        // fianco +X della torretta
    // mensola: piano a quota della torretta, sotto uno smusso che resta sopra il vassoio
    hull() {
        translate([x1 - eps, btn_y - 2.5, z_btn_tact - 1.1]) cube([eps, 5, 1.1]);
        translate([btn_x + tx + 1 - eps, btn_y - 2.5, z_btn_tact - eps]) cube([eps, 5, eps]);
        translate([x1 - eps, btn_y - 2.5, z_btn_tact - eps]) cube([btn_x + tx + 1 - x1 + eps, 5, eps]);
    }
    // la sponda +X sta sotto la cornice dell'OLED: si ferma 0,3 mm sotto di essa
    zx = oled ? min(zt, z_lid - oled_ring - 0.3) : zt;
    translate([btn_x + tx, btn_y - 2.5, z_btn_tact - eps]) cube([1, 5, zx - z_btn_tact + eps]);
    crush([btn_x + tx, btn_y], [-1, 0], 0.15, z_btn_tact, zx);
    crush([wx, btn_y], [1, 0], btn_x - tact_body[1] / 2 - wx, z_btn_tact, zt);
    for (s = [-1, 1]) {
        translate([btn_x - 1, s > 0 ? btn_y + ty : btn_y - ty - 1, z_floor - eps]) cube([2, 1, zt - z_floor + eps]);
        crush([btn_x, btn_y + s * ty], [0, -s], 0.15, z_btn_tact, zt);
    }
}

// Sponde che tengono in posizione PCB del sensore e tasto
module sensor_ribs() {
    h = tray_top;
    px = qre_pcb[0] / 2 + fit / 2;
    py = qre_pcb[1] / 2 + fit / 2;
    translate([0, sensor_y, 0]) {
        // appoggi sotto il PCB, ai due lati della finestra
        for (s = [-1, 1]) translate([s * (px - 1.5) - 1.5, -py + 0.5, z_plate - eps])
            cube([3, 2 * py - 1, z_qre_pcb - z_plate + eps]);
        // battute alle estremita' del lato lungo; quella su -X lascia uscire i fili.
        // Su +X un dentino fisso: il PCB entra di sbieco sotto il dentino, poi si abbassa
        // il lato -X, che resta fermo tra le costoline.
        lz = z_qre_pcb + qre_pcb[2] + lip_gap;
        translate([px, -3, z_plate - eps]) cube([0.8, 6, lz + lip_th - z_plate]);
        translate([px - lip_o, -3, lz]) cube([lip_o + eps, 6, lip_th]);
        translate([-px - 0.8, 2, z_plate - eps]) cube([0.8, 2.5, h - z_plate]);
        translate([-px - 0.8, -4.5, z_plate - eps]) cube([0.8, 2.5, h - z_plate]);
        for (y = [-3.25, 3.25]) crush([-px, y], [1, 0], fit / 2, z_plate - eps, h);
        // sponda sul lato verso il retro
        translate([-5, -py - 0.8, z_plate - eps]) cube([10, 0.8, h - z_plate]);
    }
    translate([0, button_y, 0]) {
        tx = tact_body[0] / 2 + 0.15;
        ty = tact_body[1] / 2 + 0.15;
        // sponde del tasto: lasciano liberi i piedini sui lati X.
        // Davanti un dentino fisso: il tasto entra di sbieco sotto il dentino e si abbassa
        // dietro; poi il PCB del QRE gli sta dietro e non lo lascia scivolare fuori.
        // Il dentino regge la spinta del pistoncino.
        tt = z_tact + tact_body[2];
        translate([-2.5, ty, z_plate - eps]) cube([5, 1, tt + lip_gap + lip_th - z_plate]);
        translate([-2.5, ty - lip_o, tt + lip_gap]) cube([5, lip_o + eps, lip_th]);
        for (s = [-1, 1]) {
            translate([s * tx + (s < 0 ? -1 : 0), -1, z_plate - eps]) cube([1, 2, tt - z_plate]);
            crush([s * tx, 0], [-s, 0], 0.15, z_plate - eps, tt);
        }
    }
}

module cutouts() {
    // apertura per il vassoio del sensore
    translate([-tray_x - tray_gap, tray_y0 - tray_gap, body_z - 1]) cube([2 * tray_x + 2 * tray_gap, tray_y1 - tray_y0 + 2 * tray_gap, floor_t + 2]);
    // USB-C SuperMini, parete posteriore
    translate([-19 - 1, sm_yc - usb_hole[0] / 2, z_sm_usb - usb_hole[1] / 2]) cube([wall + 2, usb_hole[0], usb_hole[1]]);
    translate([-19 - 1, sm_yc - usb_pocket[0] / 2, z_sm_usb - usb_hole[1] / 2 - 1.2]) cube([usb_pocket[1] + 1, usb_pocket[0], usb_hole[1] + 2.4]);
    // USB-C TP4056, fianco +X
    translate([19 - wall - 1, (tp_y0 + tp_y1) / 2 - usb_hole[0] / 2, z_tp_usb - usb_hole[1] / 2]) cube([wall + 2, usb_hole[0], usb_hole[1]]);
    translate([19 - usb_pocket[1], (tp_y0 + tp_y1) / 2 - usb_pocket[0] / 2, z_tp_usb - usb_hole[1] / 2 - 1.2]) cube([usb_pocket[1] + 1, usb_pocket[0], usb_hole[1] + 2.4]);
    // interruttore, fianco +X
    translate([19 - wall - 1, sf_y - sf_slot[0] / 2, sf_z - sf_slot[1] / 2]) cube([wall + 2, sf_slot[0], sf_slot[1]]);
    for (s = [-1, 1]) translate([19 - wall - 1, sf_y + s * sf_pitch / 2, sf_z]) rotate([0, 90, 0]) cylinder(d = sf_hole, h = wall + 2);
    // fori pilota del coperchio
    if (inserts) post_positions() {
        // foro della sede, con un invito a 45 gradi che la centra quando la scaldi
        translate([0, 0, z_lid - insert_depth]) cylinder(d = insert_hole, h = insert_depth + 1);
        translate([0, 0, z_lid - 0.6]) cylinder(d1 = insert_hole, d2 = insert_hole + 1.2, h = 0.6 + eps);
        // sotto la sede: posto per la punta della vite e per la plastica spinta giu'
        translate([0, 0, z_lid - (screw_len - lid_t) - 1.5]) cylinder(d = 2.2, h = screw_len);
    } else post_positions() translate([0, 0, z_lid - 7]) cylinder(d = m2_pilot, h = 8);
}

module body() {
    difference() {
        union() {
            difference() {
                prism(body_z, z_lid) outline();
                prism(z_floor, z_lid + 1) offset(delta = -wall) outline();
            }
            hinge_blocks();
            supports();
        }
        cutouts();
    }
    // dopo i tagli: le costoline sporgono dentro l'apertura del vassoio
    tray_lock();
    tact_bridge();
}

// ---------------------------------------------------------------------------
// Vassoio del sensore: entra da sotto, la fascia resta fuori e sporge di 1 mm.
// A parte perche' il corpo si stampa sul fondo, che deve essere piano. La
// spinta del pistoncino lo preme contro il corpo.
// ---------------------------------------------------------------------------
module tray() {
    difference() {
        union() {
            difference() {
                union() {
                    translate([-band_x, band_y[0], band_z]) cube([2 * band_x, band_y[1] - band_y[0], body_z - band_z]);
                    translate([-tray_x, tray_y0, body_z - eps]) cube([2 * tray_x, tray_y1 - tray_y0, tray_top - body_z + eps]);
                }
                translate([-tray_x + 0.6, tray_y0 + 0.6, z_plate]) cube([2 * tray_x - 1.2, tray_y1 - tray_y0 - 1.2, 5]);
            }
            sensor_ribs();
        }
        translate([-sensor_win[0] / 2, sensor_y - sensor_win[1] / 2, band_z - 1]) cube([sensor_win[0], sensor_win[1], 3]);
        translate([0, button_y, band_z - 1]) cylinder(d = button_hole, h = 3);
        // sede del tasto se il cappuccio e' corto
        if (z_tact < z_plate)
            translate([-tact_body[0] / 2 - 0.15, button_y - tact_body[1] / 2 - 0.15, z_tact])
                cube([tact_body[0] + 0.3, tact_body[1] + 0.3, 2]);
    }
}

// ---------------------------------------------------------------------------
// Coperchio
// ---------------------------------------------------------------------------
module lid() {
    difference() {
        union() {
            prism(z_lid, z_top) outline();
            // alette sopra il perno delle clip: lo tengono nella sede
            for (s = [-1, 1]) translate([s > 0 ? 15 : -21, hinge_y[0], z_lid]) cube([6, hinge_y[1] - hinge_y[0], lid_t]);
            // tacco e appoggio sotto le alette: chiudono il perno delle clip
            if (hinge_cap) for (m = [0, 1]) mirror([m, 0, 0]) hinge_cap();
            // cornice che centra l'OLED sotto la finestra
            if (oled) translate([0, oled_y, z_lid - oled_ring]) difference() {
                w = oled_pcb[0] + oled_fit; l = oled_pocket_l;
                translate([-w / 2 - 1.2, -l / 2 - 1.2, 0]) cube([w + 2.4, l + 2.4, oled_ring + eps]);
                translate([-w / 2, -l / 2, -1]) cube([w, l, oled_ring + 2]);
            }
            if (oled) oled_lock();
            if (oled) oled_ribs();
            // bordo di centraggio
            difference() {
                prism(z_lid - lip_h, z_lid + eps) offset(delta = -wall - clearance) outline();
                prism(z_lid - lip_h - 1, z_lid + 1) offset(delta = -wall - clearance - lip_t) outline();
                post_positions() translate([0, 0, z_lid - lip_h - 1]) cylinder(d = post_d + 1, h = lip_h + 2);
                // intaglio per la flangia del cappuccio
                if (btn) translate([btn_x - btn_flange / 2 - 1.5, btn_y - btn_flange / 2 - 0.8, z_lid - lip_h - 1]) cube([btn_flange + 1.5, btn_flange + 1.6, lip_h + 1]);
                // intagli sopra USB-C e interruttore
                translate([-20, sm_yc - usb_pocket[0] / 2, z_lid - lip_h - 1]) cube([6, usb_pocket[0], lip_h + 1]);
                translate([14, (tp_y0 + tp_y1) / 2 - usb_pocket[0] / 2, z_lid - lip_h - 1]) cube([6, usb_pocket[0], lip_h + 1]);
                translate([14, sf_y - sf_plate[0] / 2 - 1, z_lid - lip_h - 1]) cube([6, sf_plate[0] + 2, lip_h + 1]);
            }
            // sulla USB-C della SuperMini e sulla coda
            z_usb = z_sm + sm_pcb + sm_usb[1] + 0.2;
            translate([sm_x0 + 1, sm_yc - 2.5, z_usb]) cube([5, 5, z_lid - z_usb + eps]);
            z_tail = z_sm + sm_pcb + sm_top_h - 1.6;
            translate([sm_x1 - 3, sm_yc - 3, z_tail]) cube([2, 6, z_lid - z_tail + eps]);
            // sulla USB-C del TP4056
            z_tpu = z_tp + tp_pcb + tp_usb[1] + 0.2;
            translate([tp_x1 - 6, (tp_y0 + tp_y1) / 2 - 2.5, z_tpu]) cube([5, 5, z_lid - z_tpu + eps]);
            // sugli angoli del lato piazzole del TP4056, fuori dalle piazzole
            z_tpp = z_tp + tp_pcb + 0.2;
            for (y = [tp_y0 + 0.2, tp_y1 - 1.6]) translate([tp_x0 + 0.2, y, z_tpp]) cube([1.4, 1.4, z_lid - z_tpp + eps]);
        }
        post_positions() translate([0, 0, z_lid - 1]) cylinder(d = m2_clear, h = lid_t + 2);
        if (oled) translate([-oled_win[0] / 2, oled_y + oled_win_dy - oled_win[1] / 2, z_lid - 1]) cube([oled_win[0], oled_win[1], lid_t + 2]);
        if (btn) translate([btn_x, btn_y, z_lid - 1]) cylinder(d = btn_hole, h = lid_t + 2);
        // zone sottili, scavate dall'interno
        for (a = led_zones) translate([a[0], a[2], z_lid]) cube([a[1] - a[0], a[3] - a[2], lid_t - led_t]);
        // fili del portapile 18650 verso il TP4056
        if (pod) pod_hole(z_lid - 1, lid_t + 2);
    }
}

// ---------------------------------------------------------------------------
// Culla del portapile 18650 (batteria = "18650"). Si stampa sul fondo, senza supporti.
// Il fondo segue la pianta del coperchio fino alle colonnine: le viti del coperchio
// sotto la culla la attraversano (testa incassata) e tengono insieme culla, coperchio
// e corpo. Il portapile entra dall'alto tra le costoline; il filo dell'estremita'
// posteriore corre nel canale sotto di lui fino al foro davanti, dove scende anche
// l'altro filo, poi attraversa il coperchio e arriva al TP4056.
// Sopra le zone sottili dei LED il fondo e' forato e ai lati c'e' una feritoia.
// ---------------------------------------------------------------------------
module pod_hole(z0, h) translate([pod_wire_x + pod_wire[0] / 2 - pod_hole[0], pod_hole_y - pod_hole[1] / 2, z0]) cube([pod_hole[0], pod_hole[1], h]);

module pod() {
    ix = pod_iw / 2; ox = ix + pod_wall;
    z0 = z_top; zf = z_h18; zt = zf + h18[2];
    difference() {
        union() {
            intersection() {
                prism(z0, zf) outline();
                translate([-30, pod_y0, z0 - 1]) cube([60, front_y - pod_y0 + 1, pod_floor + 2]);
            }
            difference() {
                translate([-ox, pod_y0, z0]) cube([2 * ox, pod_y1 - pod_y0, zt - z0]);
                translate([-ix, pod_y0 + pod_wall, zf]) cube([pod_iw, pod_il, h18[2] + 1]);
            }
        }
        for (p = pod_posts) translate([p[0], p[1], 0]) {
            translate([0, 0, z0 - 1]) cylinder(d = m2_clear, h = pod_floor + 2);
            translate([0, 0, zf - pod_cb]) cylinder(d = 4.2, h = pod_cb + eps);   // testa
            translate([0, 0, zf - eps]) cylinder(d = 3.2, h = h18[2] + 1);       // cacciavite
        }
        for (a = led_zones) {
            translate([a[0], a[2], z0 - 1]) cube([a[1] - a[0], a[3] - a[2], pod_floor + 2]);
            translate([-ox - 1, a[2], z0 - 1]) cube([2 * ox + 2, a[3] - a[2], pod_floor + 1]);
        }
        translate([pod_wire_x - pod_wire[0] / 2, h18_y0, zf - pod_wire[1]]) cube([pod_wire[0], pod_hole_y - h18_y0, pod_wire[1] + 1]);
        pod_hole(z0 - 1, pod_floor + 2);
    }
    for (s = [-1, 1], y = [h18_y0 + 12, h18_y0 + h18[1] - 12])
        crush([s * ix, y], [-s, 0], h18_fit / 2, zf, zt);
    for (s = [0, 1])
        crush([0, s == 0 ? pod_y0 + pod_wall : pod_y1 - pod_wall], [0, s == 0 ? 1 : -1], h18_fit / 2, zf, zt);
}

// ---------------------------------------------------------------------------
// Clip (destra; la sinistra e' la speculare)
// ---------------------------------------------------------------------------
module clip_arm_profile() {
    polygon([[16.6, -0.3], [29.9, -0.3], [29.9, 1.0], [24.5, 3.2], [22, 5], [20.9, 8], [21.0, 11.5],
             [19.8, 13.4], [18.7, 13.65], [17.3, 13.1], [16.6, 11.8]]);
}

// Profilo del dente tra i bracci: si aggancia sotto il bordo del launcher
module clip_catch_profile() {
    polygon([[17.7, -0.3], [29.9, -0.3], [29.9, 0.7], [20.9, 0.7], [20.1, 1.6], [19.2, 2.0], [18.5, 2.0], [18.0, 1.5], [17.7, 0.7]]);
}

module extrude_y(y0, y1) translate([0, y1, 0]) rotate([90, 0, 0]) linear_extrude(y1 - y0) children();

module clip() {
    y0 = clip_y - clip_gap / 2;
    y1 = clip_y + clip_gap / 2;
    for (s = [0, 1]) extrude_y(s == 0 ? y0 - clip_arm : y1, s == 0 ? y0 : y1 + clip_arm) clip_arm_profile();
    extrude_y(y0 - eps, y1 + eps) clip_catch_profile();
    // perno
    hull() for (z = [11.5, 11.9]) translate([pivot[0], y1 + eps, z]) rotate([90, 0, 0]) cylinder(d = 2.0, h = y1 - y0 + 2 * eps);
}

// Clip montata, ruotata attorno al perno (segno positivo: dente verso l'esterno)
module mounted_clip(angle = 0, mirrored = false) {
    mirror([mirrored ? 1 : 0, 0, 0])
        translate([pivot[0], 0, pivot[1]]) rotate([0, -angle, 0]) translate([-pivot[0], 0, -pivot[1]]) clip();
}

// Coricata su un braccio: gli strati seguono il braccio, che lavora a flessione
module clip_for_print() {
    rotate([-90, 0, 0]) translate([-16.6, -clip_y - clip_gap / 2 - clip_arm, 0.3]) clip();
}

// ---------------------------------------------------------------------------
// Componenti (blocchi, per controlli e immagini)
// ---------------------------------------------------------------------------
module blk(p, size, shr = 0) translate(p + [shr, shr, shr]) cube(size - 2 * [shr, shr, shr]);

module qre(shr = 0) {
    color("firebrick") blk([-qre_pcb[0] / 2, sensor_y - qre_pcb[1] / 2, z_qre_pcb], qre_pcb, shr);
    color("black") blk([-1.7, sensor_y - 1.35, sensor_face_z], [3.4, 2.7, qre_h + eps], shr);
}

module tact(shr = 0) translate([0, button_y, 0]) {
    color("#202020") blk([-tact_body[0] / 2, -tact_body[1] / 2, z_tact], tact_body, shr);
    color("silver") blk([-1.5, -1.5, button_tip_z], [3, 3, tact_cap_l + eps], shr);
    color("gold") for (s = [-1, 1]) blk([-tact_legs / 2, s * 2.25 - 0.35, z_tact], [tact_legs, 0.7, 0.4], shr);
}

module supermini(shr = 0) {
    color("#111") blk([sm_x0, sm_y0, z_sm], [sm_l, sm_w, sm_pcb], shr);
    color("silver") blk([sm_x0 - sm_usb_out, sm_yc - sm_usb[0] / 2, z_sm + sm_pcb], [7.3, sm_usb[0], sm_usb[1]], shr);
    color("#333") blk([sm_x1 - 12, sm_y0 + 1.5, z_sm + sm_pcb], [10, sm_w - 3, 1.2], shr);
}

module tp4056(shr = 0) {
    color("royalblue") blk([tp_x0, tp_y0, z_tp], [tp_l, tp_w, tp_pcb], shr);
    color("silver") blk([tp_x1 + tp_usb_out - 7.3, (tp_y0 + tp_y1) / 2 - tp_usb[0] / 2, z_tp + tp_pcb], [7.3, tp_usb[0], tp_usb[1]], shr);
    color("#222") blk([tp_x0 + 8, tp_y0 + 6, z_tp + tp_pcb], [5, 5, 1.6], shr);
}

// Tasto esterno: stesso tasto della presenza, girato col cappuccio verso l'alto e i piedini lungo Y
module btn_tact(shr = 0) translate([btn_x, btn_y, 0]) {
    color("#202020") blk([-tact_body[1] / 2, -tact_body[0] / 2, z_btn_tact], [tact_body[1], tact_body[0], tact_body[2]], shr);
    color("silver") blk([-1.5, -1.5, z_btn_tact + tact_body[2] - eps], [3, 3, tact_cap_l + eps], shr);
    color("gold") for (s = [-1, 1]) blk([s * 2.25 - 0.35, -tact_legs / 2, z_btn_tact], [0.7, tact_legs, 0.4], shr);
}

// Cappuccio stampato: la flangia resta sotto il coperchio e appoggia sul tasto
module button(shr = 0) translate([btn_x, btn_y, z_btn]) color("dimgray") {
    cylinder(d = btn_flange - 2 * shr, h = 0.8);
    cylinder(d = btn_d - 2 * shr, h = z_top + btn_out - z_btn);
}

module oled_module(shr = 0) translate([0, oled_y, 0]) {
    color("navy") blk([-oled_pcb[0] / 2, -oled_pcb[1] / 2, z_oled], oled_pcb, shr);
    color("black") blk([-oled_glass[0] / 2, -oled_glass[1] / 2, z_oled + oled_pcb[2] - eps], oled_glass, shr);
}

module lipo_pack(shr = 0) color("lightsteelblue") blk([-lipo[0] / 2, lipo_y0 + fit / 2, z_floor + lipo_foam], lipo, shr);

module holder18650(shr = 0) color("#222") blk([-h18[0] / 2, h18_y0, z_h18], h18, shr);

module switch_sf(shr = 0) color("#303030") {
    ix = 19 - wall;
    blk([ix - 0.5, sf_y - sf_plate[0] / 2, sf_z - sf_plate[1] / 2], [0.5, sf_plate[0], sf_plate[1]], shr);
    blk([ix - sf_body[2], sf_y - sf_body[0] / 2, sf_z - sf_body[1] / 2], [sf_body[2], sf_body[0], sf_body[1]], shr);
    blk([ix - sf_body[2] - sf_pins, sf_y - 3.5, sf_z - 0.6], [sf_pins, 7, 1.2], shr);
    for (s = [-1, 1]) blk([ix - 2.1, sf_y + s * sf_pitch / 2 - 2.2, sf_z - 2.2], [1.6, 4.4, 4.4], shr);
}

module components(shr = 0) {
    qre(shr); tact(shr); supermini(shr); tp4056(shr); switch_sf(shr);
    if (pod) holder18650(shr); else lipo_pack(shr);
    if (oled) oled_module(shr);
    if (btn) { btn_tact(shr); button(shr); }
}

// Tiene solo la zona centrale, tra le colonnine del coperchio
module coupon() intersection() {
    children();
    translate([-40, coupon_y[0], -5]) cube([80, coupon_y[1] - coupon_y[0], 40]);
}

// ---------------------------------------------------------------------------
// Uscita
// ---------------------------------------------------------------------------
if (part == "body") translate([0, 0, -body_z]) body();
else if (part == "mounted_body") body();
else if (part == "tray") translate([0, 0, -band_z]) tray();
else if (part == "mounted_tray") tray();
else if (part == "lid") translate([0, 0, z_top]) rotate([180, 0, 0]) lid();
else if (part == "clips") { clip_for_print(); translate([0, 20, 0]) mirror([1, 0, 0]) clip_for_print(); }
else if (part == "button") translate([-btn_x, -btn_y, -z_btn]) button();
else if (part == "prova") {
    translate([0, 0, -body_z]) coupon() body();
    translate([45, 0, z_top]) rotate([180, 0, 0]) coupon() lid();
    translate([70, 0, 0]) { clip_for_print(); translate([16, 20, 0]) mirror([1, 0, 0]) clip_for_print(); }
    translate([80, -40, -band_z]) tray();
    if (btn) translate([55, -40, 0]) translate([-btn_x, -btn_y, -z_btn]) button();
}
else if (part == "plate") {
    translate([0, 0, -body_z]) body();
    translate([45, 0, z_top]) rotate([180, 0, 0]) lid();
    translate([70, 0, 0]) { clip_for_print(); translate([16, 20, 0]) mirror([1, 0, 0]) clip_for_print(); }
    translate([80, -40, -band_z]) tray();
    if (btn) translate([80, -50, 0]) translate([-btn_x, -btn_y, -z_btn]) button();  // fuori dall'ingombro del coperchio
    if (pod) translate([-45, 0, -z_top]) pod();
}
else if (part == "pod") { if (pod) translate([0, 0, -z_top]) pod(); }
else if (part == "mounted_pod") { if (pod) pod(); }
else if (part == "assembly") {
    color("orange") body();
    color("gold") tray();
    components();
    mounted_clip(0, false);
    mounted_clip(0, true);
    color("lightblue", 0.5) lid();
    if (pod) color("orange") pod();
}
else if (part == "mounted_lid") lid();
else if (part == "mounted_clip") mounted_clip(clip_angle, false);
else if (part == "check_qre") qre(0.1);
else if (part == "check_tact") tact(0.1);
else if (part == "check_sm") supermini(0.1);
else if (part == "check_tp") tp4056(0.1);
else if (part == "check_lipo") lipo_pack(0.1);
else if (part == "check_h18") holder18650(0.1);
else if (part == "check_sw") switch_sf(0.1);
else if (part == "check_oled") oled_module(0.1);
else if (part == "check_btn") btn_tact(0.1);
else if (part == "check_cap") button(0.1);
