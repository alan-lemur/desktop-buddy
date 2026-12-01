// The hats, as shape data shared with the web version (web/sync-hats.py copies this JSON
// into web/sprig.html, so edit it here). Units: the wearer's head is 21 wide on each side
// of x = 0 and its top is at y = 0; y is up. Each part is one of:
//   ["path", d, fill]  ["path", d, fill, lineWidth]   filled and outlined (d: M/L/Q/C/Z)
//   ["fill", d, color]                                  filled, no outline
//   ["line", d, color, width]                           stroke only
//   ["ell", cx, cy, rx, ry, fill]  (+ lineWidth, rotation)
//   ["clip", d] … ["unclip"]                            clip the parts in between
// "sprout": where the wearer's sprout pokes out of the hat (null: the hat doesn't cover it).
enum HatData {
    static let json = #"""
[
{"id":"baseballCap","name":"Baseball cap","group":"Caps","sprout":[0,9],"parts":[
 ["path","M -17 -6 C -18 13 18 13 17 -6 Z","#e0473e"],
 ["line","M 0 7.8 L 0 -6","#b8342c",1],["line","M -9 6 Q -10 0 -12 -6","#b8342c",0.8],["line","M 9 6 Q 10 0 12 -6","#b8342c",0.8],
 ["ell",0,8,2.2,1.3,"#c23a32"],
 ["path","M -15 -6 Q 0 -13 15 -6 Q 0 -8.5 -15 -6 Z","#c23a32"]]},
{"id":"snapback","name":"Snapback","group":"Caps","sprout":[0,10.5],"parts":[
 ["path","M -17 -6 C -18 15 18 15 17 -6 Z","#2c2f36"],
 ["line","M -4 6 L 3 6 L -3 1 L 4 1","#ffffff",1.6],
 ["path","M -18 -5 L 18 -5 L 17 -9 L -17 -9 Z","#22252b"],
 ["ell",9,-7,2.2,1.3,"#f2c14e",0.8]]},
{"id":"truckerHat","name":"Trucker hat","group":"Caps","sprout":[0,10.5],"parts":[
 ["path","M -17 -6 C -18 15 18 15 17 -6 Z","#ffffff"],
 ["clip","M -17 -6 C -18 15 18 15 17 -6 Z"],
 ["fill","M -20 -7 L -10 -7 L -10 16 L -20 16 Z","#3b6fb6"],["fill","M 10 -7 L 20 -7 L 20 16 L 10 16 Z","#3b6fb6"],
 ["ell",-14,4,0.7,0.7,"#ffffff"],["ell",-12,0,0.7,0.7,"#ffffff"],["ell",-15,-2,0.7,0.7,"#ffffff"],["ell",-12,7,0.7,0.7,"#ffffff"],
 ["ell",14,4,0.7,0.7,"#ffffff"],["ell",12,0,0.7,0.7,"#ffffff"],["ell",15,-2,0.7,0.7,"#ffffff"],["ell",12,7,0.7,0.7,"#ffffff"],
 ["unclip"],
 ["line","M -17 -6 C -18 15 18 15 17 -6 Z","#4b2d28",1.4],
 ["path","M -5 -1 L 5 -1 L 5 5 L -5 5 Z","#f2c14e",1],
 ["path","M -15 -6 Q 0 -13 15 -6 Q 0 -8.5 -15 -6 Z","#3b6fb6"]]},
{"id":"dadHat","name":"Dad hat","group":"Caps","sprout":[0,6.5],"parts":[
 ["path","M -17 -5 C -18 9 18 9 17 -5 Z","#d8c3a0"],
 ["line","M 0 5.8 L 0 -5","#c2aa82",0.8],
 ["ell",0,1,1.8,1.2,"#6fa36a"],
 ["path","M -15 -5 Q 0 -12 15 -5 Q 0 -7.5 -15 -5 Z","#cbb38c"]]},
{"id":"fittedCap","name":"Fitted cap","group":"Caps","sprout":[0,9.8],"parts":[
 ["path","M -17 -6 C -18 14 18 14 17 -6 Z","#233a6b"],
 ["path","M 0 6 L 1.4 2.5 L 5 2.4 L 2.2 0.2 L 3.2 -3.2 L 0 -1.2 L -3.2 -3.2 L -2.2 0.2 L -5 2.4 L -1.4 2.5 Z","#ffffff",0.6],
 ["path","M -18 -5 L 18 -5 L 17 -9 L -17 -9 Z","#1b2d55"],
 ["ell",10,-7,2.3,1.4,"#e6d47a",0.8]]},
{"id":"visor","name":"Visor","group":"Caps","sprout":null,"parts":[
 ["path","M -17 -3 L 17 -3 L 17 2 L -17 2 Z","#ffffff"],
 ["path","M -16 -3 Q 0 -11 16 -3 Q 0 -6 -16 -3 Z","#3aa36a"]]},

{"id":"flatCap","name":"Flat cap","group":"Classic","sprout":[0,4.5],"parts":[
 ["path","M -19 -4 C -20 7 20 7 19 -4 Z","#8b6b4a"],
 ["clip","M -19 -4 C -20 7 20 7 19 -4 Z"],
 ["line","M -20 -4 L -12 8 M -12 -4 L -4 8 M -4 -4 L 4 8 M 4 -4 L 12 8 M 12 -4 L 20 8","#76583a",0.7],
 ["unclip"],
 ["path","M -16 -4 Q 0 -9 16 -4 Q 0 -6 -16 -4 Z","#74583b"]]},
{"id":"newsboyCap","name":"Newsboy cap","group":"Classic","sprout":[0,11],"parts":[
 ["path","M -20 -4 C -24 14 24 14 20 -4 Z","#8d8f96"],
 ["line","M 0 9 L -14 -3 M 0 9 L -5 -4 M 0 9 L 5 -4 M 0 9 L 14 -3","#6c6e75",0.8],
 ["ell",0,9.5,2.2,1.4,"#6c6e75"],
 ["path","M -12 -4 Q 0 -9 12 -4 Q 0 -6 -12 -4 Z","#6c6e75"]]},
{"id":"fedora","name":"Fedora","group":"Classic","sprout":[0,13.5],"parts":[
 ["ell",0,-4,30,4.5,"#3f434c"],
 ["path","M -14 -3 L -13 13 Q -6 16 0 12 Q 6 16 13 13 L 14 -3 Z","#4a4f5a"],
 ["path","M -14 -3 L 14 -3 L 13.6 2 L -13.6 2 Z","#2a2c31"]]},
{"id":"panamaHat","name":"Panama hat","group":"Classic","sprout":[0,13.5],"parts":[
 ["ell",0,-4,30,4.5,"#e6d6ae"],
 ["path","M -14 -3 L -13 13 Q -6 16 0 12 Q 6 16 13 13 L 14 -3 Z","#efe3c2"],
 ["path","M -14 -3 L 14 -3 L 13.6 2 L -13.6 2 Z","#2a2c31"]]},
{"id":"trilby","name":"Trilby","group":"Classic","sprout":[0,11.5],"parts":[
 ["ell",0,-3,23,3.2,"#6a4c33",1.4,-0.06],
 ["path","M -13 -3 L -12 11 Q -6 13 0 10 Q 6 13 12 11 L 13 -3 Z","#7a5a3e"],
 ["path","M -13 -3 L 13 -3 L 12.7 1.5 L -12.7 1.5 Z","#3a2a1c"],
 ["path","M 9 1 Q 15 7 13 12 Q 11 6 9 1 Z","#4f8a5a",1]]},
{"id":"porkPieHat","name":"Pork pie hat","group":"Classic","sprout":[0,9.5],"parts":[
 ["ell",0,-3,25,3,"#5a5e66"],
 ["path","M -13 -3 L -13 8 L 13 8 L 13 -3 Z","#6b6f78"],
 ["ell",0,8,13,1.6,"#585c64",1],
 ["path","M -13 -3 L 13 -3 L 13 1 L -13 1 Z","#2a2c31"]]},
{"id":"bowlerHat","name":"Bowler hat","group":"Classic","sprout":[0,12.5],"parts":[
 ["ell",0,-3,25,3.5,"#1f1f23"],
 ["path","M -14 -3 C -15 20 15 20 14 -3 Z","#2b2b30"],
 ["path","M -14 -3 L 14 -3 L 14 1 L -14 1 Z","#46424c"]]},
{"id":"topHat","name":"Top hat","group":"Classic","sprout":[0,29],"parts":[
 ["ell",0,-3,25,4,"#1f1f23"],
 ["path","M -13 -3 L -14 27 Q 0 29 14 27 L 13 -3 Z","#2b2b30"],
 ["path","M -13 -3 L 13 -3 L 13.2 3 L -13.2 3 Z","#a33a3a"],
 ["ell",0,27.5,14,2,"#3a3a40"]]},
{"id":"clocheHat","name":"Cloche hat","group":"Classic","sprout":[0,14],"parts":[
 ["path","M -19 -9 Q -21 15 0 15 Q 21 15 19 -9 Q 0 -6 -19 -9 Z","#8a4f7d"],
 ["path","M -18 -4 Q 0 -1 18 -4 L 18.5 -0.5 Q 0 2.5 -18.5 -0.5 Z","#e8b7d4",1],
 ["ell",11,-1.5,3.5,2,"#e8b7d4",1],["ell",16,-1.5,3,2,"#e8b7d4",1],["ell",13.5,-1.5,1.4,1.4,"#c98ab8",0.8]]},
{"id":"deerstalker","name":"Deerstalker","group":"Classic","sprout":[0,13],"parts":[
 ["path","M -18 -4 C -19 16 19 16 18 -4 Z","#9a7b58"],
 ["clip","M -18 -4 C -19 16 19 16 18 -4 Z"],
 ["line","M -20 0 L 20 0 M -20 4 L 20 4 M -20 8 L 20 8 M -12 -5 L -12 14 M -6 -5 L -6 14 M 0 -5 L 0 14 M 6 -5 L 6 14 M 12 -5 L 12 14","#7a5e40",0.7],
 ["unclip"],
 ["path","M -9 9 L -4 14 L -1 11 Z","#87694a",1],["path","M 9 9 L 4 14 L 1 11 Z","#87694a",1],
 ["ell",0,12.5,2.5,1.4,"#6b4f33"],
 ["path","M -14 -4 Q 0 -10 14 -4 Q 0 -6 -14 -4 Z","#87694a"]]},

{"id":"cowboyHat","name":"Cowboy hat","group":"Sun & Outdoors","sprout":[0,11],"parts":[
 ["path","M -36 4 Q -30 -2 -18 -4 Q 0 -8 18 -4 Q 30 -2 36 4 Q 28 -10 0 -10 Q -28 -10 -36 4 Z","#b07a45"],
 ["path","M -14 -4 L -13 12 Q -7 17 -3 12 L 0 9 L 3 12 Q 7 17 13 12 L 14 -4 Z","#c08a52"],
 ["path","M -14 -4 L 14 -4 L 13.7 0 L -13.7 0 Z","#6b4426"]]},
{"id":"bucketHat","name":"Bucket hat","group":"Sun & Outdoors","sprout":[0,12],"parts":[
 ["path","M -24 -10 L 24 -10 L 18 -2 L -18 -2 Z","#e892a6"],
 ["line","M -21.5 -7 L 21.5 -7","#d77f95",0.8],
 ["path","M -16 -2 L -14 10 Q 0 13 14 10 L 16 -2 Z","#f2a7b8"]]},
{"id":"boonieHat","name":"Boonie hat","group":"Sun & Outdoors","sprout":[0,12],"parts":[
 ["line","M -16 -4 Q -18 -14 -10 -18","#3d4226",1],
 ["path","M -28 -11 Q 0 -14 28 -11 L 19 -2 L -19 -2 Z","#6c7546"],
 ["path","M -16 -2 L -15 10 Q 0 13 15 10 L 16 -2 Z","#7a8450"],
 ["path","M -16 -2 L 16 -2 L 15.6 2 L -15.6 2 Z","#5a6138",1],
 ["ell",-9,6,1,1,"#3d4226"],["ell",9,6,1,1,"#3d4226"]]},
{"id":"sunHat","name":"Sun hat","group":"Sun & Outdoors","sprout":[0,9.8],"parts":[
 ["path","M -38 -6 Q -36 -1 -20 -1 L 20 -1 Q 36 -1 38 -6 Q 20 -11 0 -11 Q -20 -11 -38 -6 Z","#e5c47a"],
 ["path","M -15 -2 C -16 13 16 13 15 -2 Z","#ecd08e"],
 ["path","M -15 -2 L 15 -2 L 14.8 2.5 L -14.8 2.5 Z","#f29bb4",1],
 ["ell",11,0,3,1.8,"#f29bb4",1],["ell",15.5,0.5,2.6,1.6,"#f29bb4",1]]},
{"id":"wideBrimHat","name":"Wide-brim hat","group":"Sun & Outdoors","sprout":[0,11],"parts":[
 ["ell",0,-4,37,5.5,"#25212a"],
 ["path","M -15 -3 C -16 16 16 16 15 -3 Z","#2f2a33"],
 ["path","M -15 -3 L 15 -3 L 14.8 0.5 L -14.8 0.5 Z","#b38a4a"]]},
{"id":"sombrero","name":"Sombrero","group":"Sun & Outdoors","sprout":[0,24],"parts":[
 ["path","M -46 2 Q -40 -9 0 -9 Q 40 -9 46 2 Q 30 -4 0 -4 Q -30 -4 -46 2 Z","#e9b54a"],
 ["line","M -43 -0.5 Q 0 -12 43 -0.5","#3b8f5a",1.4],
 ["path","M -13 -4 L -6 22 Q 0 25 6 22 L 13 -4 Z","#e9b54a"],
 ["line","M -12.5 1 L -10 4 L -7 1 L -4 4 L -1 1 L 2 4 L 5 1 L 8 4 L 11 1 L 12.2 2.8","#d6453d",1.6]]},
{"id":"strawHat","name":"Straw hat","group":"Sun & Outdoors","sprout":[0,10.5],"parts":[
 ["ell",0,-4,33,5,"#e7c565"],
 ["line","M -28 -4 L 28 -4","#d6b354",0.7],
 ["path","M -15 -3 C -16 14 16 14 15 -3 Z","#efd27a"],
 ["line","M -14 4 L 14 4 M -11 8 L 11 8","#d6b354",0.8],
 ["path","M -15 -3 L 15 -3 L 14.8 0.5 L -14.8 0.5 Z","#c9403a",1]]},
{"id":"safariHat","name":"Safari hat","group":"Sun & Outdoors","sprout":[0,17],"parts":[
 ["path","M -26 -6 Q 0 -10 26 -6 L 18 -1 L -18 -1 Z","#cdb98a"],
 ["path","M -17 -2 C -18 22 18 22 17 -2 Z","#d9c79a"],
 ["path","M -17 -2 L 17 -2 L 16.8 2 L -16.8 2 Z","#8a7650",1],
 ["ell",0,15.5,2.5,1.5,"#cdb98a"]]},

{"id":"beanie","name":"Beanie","group":"Cozy","sprout":null,"parts":[
 ["path","M -18 -6 C -19 19 19 19 18 -6 Z","#e8b03a"],
 ["path","M -18.5 -8 L 18.5 -8 L 18.5 -1 L -18.5 -1 Z","#d69e2c"],
 ["line","M -15 -7 L -15 -2 M -11 -7 L -11 -2 M -7 -7 L -7 -2 M -3 -7 L -3 -2 M 1 -7 L 1 -2 M 5 -7 L 5 -2 M 9 -7 L 9 -2 M 13 -7 L 13 -2","#c48d22",0.8],
 ["ell",0,16,5,5,"#f6e3b4"]]},
{"id":"beret","name":"Beret","group":"Cozy","sprout":[-4,8],"parts":[
 ["ell",3,3,22,6.5,"#d6453d",1.4,0.18],
 ["line","M 3 9 L 4 12.5","#4b2d28",1.8]]},
{"id":"ushanka","name":"Ushanka","group":"Cozy","sprout":[0,11],"parts":[
 ["ell",-20,-8,6,9,"#6b4730"],["ell",20,-8,6,9,"#6b4730"],
 ["path","M -18 -4 C -19 15 19 15 18 -4 Z","#8a5f40"],
 ["path","M -18 -6 L 18 -6 L 17 3 Q 0 6 -17 3 Z","#c9a47e"],
 ["path","M 0 2.6 L 0.9 0.3 L 3.2 0.2 L 1.4 -1.3 L 2 -3.6 L 0 -2.2 L -2 -3.6 L -1.4 -1.3 L -3.2 0.2 L -0.9 0.3 Z","#d6453d",0.6]]},
{"id":"aviatorHat","name":"Aviator hat","group":"Cozy","sprout":[0,11],"parts":[
 ["path","M -18 -4 L -20 -16 Q -16 -19 -13 -14 L -14 -4 Z","#7a4e33"],["path","M 18 -4 L 20 -16 Q 16 -19 13 -14 L 14 -4 Z","#7a4e33"],
 ["path","M -18 -6 C -19 15 19 15 18 -6 Z","#8a5a3a"],
 ["line","M -18 -5 Q 0 -2 18 -5","#f3e7d3",2.5],
 ["line","M -18 3 L 18 3","#5a3a26",2],
 ["ell",-7,3,4.5,4.5,"#9fd3e6",1.6],["ell",7,3,4.5,4.5,"#9fd3e6",1.6]]},

{"id":"graduationCap","name":"Graduation cap","group":"Job & Sport","sprout":[0,8.5],"parts":[
 ["path","M -16 -4 L -16 4 Q 0 7 16 4 L 16 -4 Z","#2b2b30"],
 ["path","M -27 7 L 0 14 L 27 7 L 0 0 Z","#33333a"],
 ["line","M 0 7 L 18 5 L 19 -6","#e2b84a",1.3],
 ["ell",19,-8,1.6,3,"#e2b84a",1],
 ["ell",0,7,1.6,1,"#e2b84a",0.8]]},
{"id":"chefHat","name":"Chef's hat","group":"Job & Sport","sprout":[0,26],"parts":[
 ["path","M -15 3 C -24 8 -20 22 -10 19 C -8 28 8 28 10 19 C 20 22 24 8 15 3 Z","#ffffff"],
 ["line","M -6 3 L -7 14 M 0 3 L 0 16 M 6 3 L 7 14","#dedede",0.9],
 ["path","M -15 -4 L 15 -4 L 15 3 L -15 3 Z","#ffffff"]]},
{"id":"hardHat","name":"Hard hat","group":"Job & Sport","sprout":[0,15],"parts":[
 ["path","M -22 -4 Q 0 -8 22 -4 L 20 -1 L -20 -1 Z","#e6b021"],
 ["path","M -17 -2 C -18 19 18 19 17 -2 Z","#f5c330"],
 ["path","M -3 -1 L -3 14 Q 0 15.5 3 14 L 3 -1 Z","#e6b021",1],
 ["ell",9,5,2.5,2.5,"#3a9c5a",0.8]]},
{"id":"helmet","name":"Helmet","group":"Job & Sport","sprout":[0,16],"parts":[
 ["line","M -18 -3 L -16 -14 M 18 -3 L 16 -14","#333333",1.2],
 ["path","M -19 -3 C -20 20 20 20 19 -3 Z","#3d8fd6"],
 ["ell",-8,7,2,4.5,"#2a5f91",0,0.3],["ell",0,9,2,5,"#2a5f91",0],["ell",8,7,2,4.5,"#2a5f91",0,-0.3],
 ["line","M -17 1 Q 0 5 17 1","#ffffff",1.5]]},
{"id":"ridingHelmet","name":"Riding helmet","group":"Job & Sport","sprout":[0,15],"parts":[
 ["line","M -17 -3 L -15 -14 M 17 -3 L 15 -14","#6b4a2a",1.5],
 ["path","M -17 -4 C -18 18 18 18 17 -4 Z","#232329"],
 ["ell",0,13,2,1.2,"#3a3a42"],
 ["path","M -14 -4 Q 0 -10 14 -4 Q 0 -6 -14 -4 Z","#18181c"]]},
{"id":"sailorHat","name":"Sailor hat","group":"Job & Sport","sprout":[0,10.5],"parts":[
 ["path","M -15 -2 C -16 15 16 15 15 -2 Z","#ffffff"],
 ["path","M -18 -6 L 18 -6 L 18 1 Q 0 3 -18 1 Z","#f4f4f4"],
 ["line","M -17 -2.5 L 17 -2.5","#c9d3e0",0.8]]},

{"id":"pilgrimHat","name":"Pilgrim hat","group":"Occasion & Tradition","sprout":[0,21],"parts":[
 ["ell",0,-3,27,3.5,"#1f1f23"],
 ["path","M -13 -3 L -11 20 L 11 20 L 13 -3 Z","#2b2b30"],
 ["path","M -13 -3 L 13 -3 L 12.6 3 L -12.6 3 Z","#3d3d45"],
 ["path","M -4 -2.6 L 4 -2.6 L 4 2.6 L -4 2.6 Z","#e2b84a",1],
 ["fill","M -2 -1.2 L 2 -1.2 L 2 1.2 L -2 1.2 Z","#3d3d45"]]},
{"id":"fascinator","name":"Fascinator","group":"Occasion & Tradition","sprout":null,"parts":[
 ["path","M 9 3 Q 3 16 -2 21 Q 7 14 9 3 Z","#f5b8cf",1],
 ["path","M 13 3 Q 16 17 11 23 Q 18 13 13 3 Z","#ffffff",1],
 ["path","M 11 3 Q 10 16 6 22 Q 13 13 11 3 Z","#e46a9a",1],
 ["ell",11,2,10,3.6,"#e46a9a",1.3,0.35],
 ["line","M 2 -1 Q 11 -5 20 5 M 4 3 Q 12 -2 19 7","#c0507f",0.6],
 ["ell",10,4,2,2,"#ffffff",0.8]]},
{"id":"turban","name":"Turban","group":"Occasion & Tradition","sprout":[0,13],"parts":[
 ["path","M -19 -5 C -21 18 21 18 19 -5 Q 0 -1 -19 -5 Z","#e38b2e"],
 ["line","M -18 -1 Q 0 6 18 2 M -16 5 Q 2 12 15 9 M -12 10 Q 2 15 10 13","#c4711c",1.1],
 ["ell",0,2,3,3.5,"#3aa7a0",1]]},
{"id":"fez","name":"Fez","group":"Occasion & Tradition","sprout":[-4,13.5],"parts":[
 ["path","M -14 -4 L -11 13 L 11 13 L 14 -4 Z","#c8342e"],
 ["ell",0,13,11,1.8,"#b02c27",1],
 ["line","M 0 13.5 Q 9 15 12 6","#222222",1.2],
 ["ell",12.5,3.5,1.8,3.2,"#222222",0.6]]},
{"id":"kufi","name":"Kufi","group":"Occasion & Tradition","sprout":[0,9.5],"parts":[
 ["path","M -16 -4 L -16 5 Q 0 12 16 5 L 16 -4 Z","#f1e9d6"],
 ["line","M -15 -0.5 L -12 2.5 L -9 -0.5 L -6 2.5 L -3 -0.5 L 0 2.5 L 3 -0.5 L 6 2.5 L 9 -0.5 L 12 2.5 L 15 -0.5","#c9a14a",1.1]]}
]
"""#
}
