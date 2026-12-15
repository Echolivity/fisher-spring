{
 "patcher": {
  "fileversion": 1,
  "appversion": {
   "major": 8,
   "minor": 6,
   "revision": 0,
   "architecture": "x64",
   "modernui": 1
  },
  "classnamespace": "box",
  "rect": [
   40,
   80,
   1300,
   900
  ],
  "openrect": [
   0,
   0,
   740,
   169
  ],
  "openinpresentation": 1,
  "devicewidth": 740.0,
  "default_fontsize": 10.0,
  "default_fontname": "Arial",
  "gridsize": [
   8,
   8
  ],
  "boxes": [
   {
    "box": {
     "id": "obj-1",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "signal"
     ],
     "patching_rect": [
      40,
      40,
      80,
      22
     ],
     "text": "plugin~"
    }
   },
   {
    "box": {
     "id": "obj-2",
     "maxclass": "newobj",
     "numinlets": 3,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "signal"
     ],
     "patching_rect": [
      40,
      160,
      160,
      22
     ],
     "text": "gen~",
     "patcher": {
      "fileversion": 1,
      "appversion": {
       "major": 8,
       "minor": 6,
       "revision": 0,
       "architecture": "x64",
       "modernui": 1
      },
      "classnamespace": "dsp.gen",
      "rect": [
       50,
       50,
       760,
       740
      ],
      "boxes": [
       {
        "box": {
         "id": "obj-1",
         "maxclass": "codebox",
         "code": "// ECHOLIVITY gen~ FRONT\n// Port of reference/engine.py: input_stage(), predelay, convolution send routing.\n// in1 L, in2 R, in3 spring->IR send (tapout~, Model>IR only)\n// out1 engine input eng (mono), out2 convolution input\n// gen~ rule: function definitions must come before every other statement\n\nasym(x, k, b) {\n\ttb = tanh(k * b);\n\ts2 = 1 - tb * tb;\n\treturn (tanh(k * (x + b)) - tb) / (k * s2);\n}\n\nParam drive(0.25, min=0, max=1);\nParam predelay(0, min=0, max=250);\nParam engine_mode(2, min=0, max=4);\nParam kick(0, min=0, max=1000000000);      // KICK button: a counter, every change hits the tank\nParam kick_strength(0.7, min=0, max=1);\n\nHistory pe_lp(0);\nHistory de_lp(0);\nHistory dcx(0);\nHistory dcy(0);\nHistory pd_sm(-1);\nDelay pd(30000);\n// spring kick (reference/engine.py kick_gen): samples since kick, strength, thump phase, LCG A\nHistory kprev(0);\nHistory kn(1000000000);\nHistory ka(0);\nHistory kph(0);\nHistory kra(12345);\nHistory kb1(0);\nHistory kb2(0);\nHistory kb3(0);\n\nmono = 0.5 * (in1 + in2);\n\na_pe = 1 - exp(-twopi * 1500 / samplerate);\npe = 1.5 * drive;\nk = pow(10, drive * 1.5);\nmakeup = pow(k, -0.8);\nh = clamp((drive - 0.6) / 0.4, 0, 1);\nr_dc = 1 - twopi * 10 / samplerate;\n\n// pre-emphasis -> soft/hard saturation -> de-emphasis -> DC block\np1 = pe_lp + a_pe * (mono - pe_lp);\npe_lp = fixdenorm(p1);\nxe = mono + pe * (mono - p1);\nkx = k * xe;\nsoft = asym(kx, 1, 0.15);\nhard = kx / pow(1 + pow(abs(kx), 6), 1 / 6);\ny = ((1 - h) * soft + h * hard) * makeup;\nd1 = de_lp + a_pe * (y - de_lp);\nde_lp = fixdenorm(d1);\ny2 = d1 + (y - d1) / (1 + pe);\ndc = y2 - dcx + r_dc * dcy;\ndcx = y2;\ndcy = fixdenorm(dc);\n\ne0 = dc;\n\n// predelay (smoothed, linear interpolation)\npd_t = predelay * 0.001 * samplerate;\npd_s = pd_sm < 0 ? pd_t : pd_sm + (pd_t - pd_sm) * 0.002;   // ~10 ms glide, starts on target\npd_sm = pd_s;\npd.write(e0);\neng = pd_s < 1 ? e0 : pd.read(pd_s, interp=\"linear\");\n\n// spring kick (voiced on recordings of real tank hits): burst 220 Hz..1.5 kHz (40 ms)\n// + thud 190 -> 50 Hz (110 ms) + 3 ms crack, into both engines\nkt = 0; kf = 0; ksn = 0; ke = 0; kna = 0; kcl = 0;\nif (kick != kprev) {\n\tkprev = kick;\n\tkn = 0;\n\tka = kick_strength;\n\tkph = 0;\n}\nkra = kra * 1664525 + 1013904223;\nkra = kra - 4294967296 * floor(kra / 4294967296);\nkna = (kra / 2147483648 - 1) * sqrt(samplerate / 48000);\nkcl = 1 - exp(-twopi * min(1500, 0.45 * samplerate) / samplerate);\nif (kn < 3 * samplerate) {\n\tkt = kn / samplerate;\n\tkb1 = kb1 + (1 - exp(-twopi * 220 / samplerate)) * (kna - kb1);\n\tkb2 = kb2 + kcl * ((kna - kb1) - kb2);\n\tkb3 = kb3 + kcl * (kb2 - kb3);\n\tkf = 50 + 140 * exp(-kt / 0.07);\n\tksn = sin(kph);\n\tkph = kph + twopi * kf / samplerate;\n\tkph = kph > twopi ? kph - twopi : kph;\n\tke = ka * (2.6 * exp(-kt / 0.04) * kb3 + 0.33 * exp(-kt / 0.11) * ksn + 0.1 * exp(-kt / 0.003) * kna);\n\tkn = kn + 1;\n}\neng = eng + ke;\n\nout1 = eng;\n// Model>IR: the IR is excited by the spring output plus half the direct signal\n// Model mode never hears the convolver: feed it silence so it goes idle (no CPU) once its tail has run out\nout2 = floor(engine_mode + 0.5) == 1 ? 0 : (engine_mode > 3.5 ? (in3 + 0.5 * eng) : eng);\n",
         "fontface": 0,
         "fontname": "<Monospaced>",
         "fontsize": 11,
         "numinlets": 3,
         "numoutlets": 2,
         "outlettype": [
          "",
          ""
         ],
         "patching_rect": [
          20,
          60,
          700,
          600
         ]
        }
       },
       {
        "box": {
         "id": "obj-2",
         "maxclass": "newobj",
         "text": "in 1",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          20,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-3",
         "maxclass": "newobj",
         "text": "in 2",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          100,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-4",
         "maxclass": "newobj",
         "text": "in 3",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          180,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-5",
         "maxclass": "newobj",
         "text": "out 1",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          20,
          680,
          45,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-6",
         "maxclass": "newobj",
         "text": "out 2",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          100,
          680,
          45,
          22
         ]
        }
       }
      ],
      "lines": [
       {
        "patchline": {
         "source": [
          "obj-2",
          0
         ],
         "destination": [
          "obj-1",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-3",
          0
         ],
         "destination": [
          "obj-1",
          1
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-4",
          0
         ],
         "destination": [
          "obj-1",
          2
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          0
         ],
         "destination": [
          "obj-5",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          1
         ],
         "destination": [
          "obj-6",
          0
         ]
        }
       }
      ]
     },
     "varname": "ech_front"
    }
   },
   {
    "box": {
     "id": "obj-3",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "signal",
      "signal"
     ],
     "patching_rect": [
      40,
      240,
      120,
      22
     ],
     "text": "gen~",
     "patcher": {
      "fileversion": 1,
      "appversion": {
       "major": 8,
       "minor": 6,
       "revision": 0,
       "architecture": "x64",
       "modernui": 1
      },
      "classnamespace": "dsp.gen",
      "rect": [
       50,
       50,
       760,
       740
      ],
      "boxes": [
       {
        "box": {
         "id": "obj-1",
         "maxclass": "codebox",
         "code": "// ECHOLIVITY gen~ CONVOLUTION  (zero latency, non-uniform partitions)\n// Mono in -> stereo out. Output = exact linear convolution with the conditioned IR,\n// no added delay. Four stages, each hidden behind the IR segment it covers:\n//\n//   HEAD  h[0 .. 128)       direct-form FIR                     latency 0\n//   MID   h[128 .. 4B)      overlap-save, 64-sample partitions  latency 128 = its offset\n//   TAIL  h[4B .. 32B)      overlap-save, B-sample partitions   latency 4B  = its offset (<= 28 partitions)\n//   FAR   h[32B .. end)     overlap-save, 8B-sample partitions  latency 32B = its offset\n//                           (B = 512 at <=48 kHz, 1024 at 88.2/96 kHz)\n// Cost per sample grows with the number of partitions; FAR's partitions are 8x longer, so a long\n// IR costs about a fifth of a uniform B-partition layout (v2, 12 Dec 2026).\n//\n// TAIL and FAR pipelines, one stage per block so no sample does more than its share:\n//   block j+1: forward FFT of input frame j      (spread over the block)\n//   block j+2: multiply-accumulate all partitions (spread)\n//   block j+3: inverse FFT, L and R in one complex transform (spread)\n//   block j+4: played out                         -> latency 4 blocks = the stage's offset\n// MID runs its two 128-point FFTs at its own 64-sample boundary (small).\n//\n// H buffer ---echH (2 channels, L/R), written by ech_ir_loader.js: a header, then one slot per\n// sample rate. gen~ picks the slot whose rate equals samplerate, so an offline export at another\n// rate needs no rebuild. Header: [0] version 2, [1] slots, slot s at 2+6s: rate, base, B, K1, K2.\n// Slot (offsets from base): [0,128) head taps | [128, offT) mid spectra | [offT, offF) tail\n// spectra | [offF, ...) far spectra, each partition (bins+1)*2 values {re, im}.\n// nparts < 0 mutes the convolver (IR being rewritten / none loaded).\n// IDLE: after the input has been silent longer than the IR plus the pipelines, every buffer holds\n// exact zeros, so all work is skipped until the input moves again (Model mode feeds silence).\n// in1 mono input; out1 L, out2 R\n\nParam nparts(-1, min=-1, max=400);\nParam bsize(512, min=64, max=1024);\nBuffer H(\"echH_unbound\");\n\n// head\nData xh(256);\nData ht(128, 2);\nHistory xw(0);\n// mid\nData minb(128);\nData mfdl(8320);\nData macc(130, 2);\nData mre(128);\nData mim(128);\nData mtw(64, 2);\nData mrev(128);\nData moutb(64, 2);\nHistory mcnt(0);\nHistory mpos(0);\n// tail\nData tring(3072);\nData tfdl(60000);\nData tacc(2050, 4);\nData toutb(1024, 4);\nData fre(2048);\nData fim(2048);\nData ire(2048);\nData iim(2048);\nData tw(1024, 2);\nData rev(2048);\nData p2(16);\nData revh(1024);\nData revh2(8192);\nData btabh(5120, 3);\nData btabh2(53248, 3);\nData btab(11264, 3);\nData btab2(114688, 3);\nHistory tcnt(0);\nHistory tblk(0);\nHistory tpos(0);\nHistory fstart(0);\nHistory bank(0);\nHistory initB(0);\nHistory initK(-2);\nHistory initK2(-2);\n// far tail (B2 = 8B, N2 = 16B)\nData fring(24576);\nData ffdl(1500000);\nData facc(16386, 4);\nData foutb(8192, 4);\nData gre(16384);\nData gim(16384);\nData hre(16384);\nData him(16384);\nData tw2(8192, 2);\nData rev2(16384);\nHistory fcnt(0);\nHistory fblk(0);\nHistory fpos(0);\nHistory ffst(0);\nHistory fbank(0);\n// slot / idle\nHistory cursr(0);\nHistory hbase(0);\nHistory hB(512);\nHistory hK1(0);\nHistory hK2(0);\nHistory zrun(0);\n\n// gen~ scoping: declare every variable used inside loops/ifs at the top level\ni = 0; j = 0; k = 0; b = 0; m = 0; u = 0; k0 = 0; k1 = 0; u0 = 0; u1 = 0; slot = 0;\nfb = 0; hb = 0; xr = 0; xi = 0; hlr = 0; hli = 0; hrr = 0; hri = 0; v = 0;\ntr = 0; ti = 0; s = 0; r = 0; half = 0; grp = 0; kk = 0; ia = 0; ib = 0; tix = 0;\nwr = 0; wi = 0; pr = 0; pi2 = 0; vr = 0; vi = 0; ur = 0; ui = 0; base = 0;\nalr = 0; ali = 0; arr = 0; ari = 0; q = 0; nb = 0; ab = 0; wb = 0; yl = 0; yr = 0;\nhl = 0; hr = 0; ml = 0; mr = 0; tl = 0; trr = 0; lg = 0; KS = 0;\nfl = 0; frr = 0; sl = 0; found = 0; KS2 = 0; c2 = 0; ab2 = 0; wb2 = 0; c = 0; busy = 0;\nar = 0; ai = 0; br = 0; bi = 0; er = 0; ei = 0; orr = 0; oi = 0;\nb0 = 0; b1 = 0; sl0 = 0; sl1 = 0; sr0 = 0; sr1 = 0;\n\n// ---------------- slot for this sample rate ----------------\non = nparts >= 0;\nif (on && (cursr != samplerate || initK == -2)) {\n\tfound = 0;\n\tfor (sl = 0; sl < peek(H, 1, 0); sl += 1) {\n\t\tif (found == 0 && peek(H, 2 + 6 * sl, 0) == samplerate) {\n\t\t\thbase = peek(H, 3 + 6 * sl, 0);\n\t\t\thB = peek(H, 4 + 6 * sl, 0);\n\t\t\thK1 = peek(H, 5 + 6 * sl, 0);\n\t\t\thK2 = peek(H, 6 + 6 * sl, 0);\n\t\t\tfound = 1;\n\t\t}\n\t}\n\tif (found == 0) {\n\t\thK1 = -1;\n\t}\n\tcursr = samplerate;\n}\nif (!on) {\n\tcursr = 0;\n}\non = on && hK1 >= 0;\nB = floor(hB);\nN = 2 * B;\nHB = floor(hbase);\nK = on ? floor(hK1) : -1;\nKT = max(K, 0);\nKS = KT + 1;                       // tail FDL slots: one spare, written while the others are read\nK2 = on ? floor(hK2) : -1;\nKF = max(K2, 0);\nKS2 = KF + 1;\nB2 = 8 * B;\nN2 = 2 * B2;\nBM = 64;\nNM = 128;\nKM = floor((4 * B - 128) / 64);\noffT = 128 + KM * (BM + 1) * 2;\noffF = offT + KT * (B + 1) * 2;\nlg = floor(log(N) / log(2) + 0.5);\nlg2 = lg + 3;\nUF = B + (B / 2) * (lg - 1) + (B + 1);           // forward job: load, butterflies, store\nUI = N + (B + 1) + (N / 2) * lg + B;       // inverse job: load, clear, butterflies, output\nUF2 = B2 + (B2 / 2) * (lg2 - 1) + (B2 + 1);\nUI2 = N2 + (B2 + 1) + (N2 / 2) * lg2 + B2;\n\n// ---------------- (re)initialise on block size / partition count change ----------------\nif (initB != B || initK != K || initK2 != K2) {\n\tfor (i = 0; i < NM / 2; i += 1) {\n\t\tpoke(mtw, cos(twopi * i / NM), i, 0);\n\t\tpoke(mtw, sin(twopi * i / NM), i, 1);\n\t}\n\tfor (i = 0; i < NM; i += 1) {\n\t\tj = 0; m = i;\n\t\tfor (k = 0; k < 7; k += 1) {\n\t\t\tj = j * 2 + (m % 2);\n\t\t\tm = floor(m / 2);\n\t\t}\n\t\tpoke(mrev, j, i);\n\t\tpoke(minb, 0, i);\n\t}\n\tfor (i = 0; i < N / 2; i += 1) {\n\t\tpoke(tw, cos(twopi * i / N), i, 0);\n\t\tpoke(tw, sin(twopi * i / N), i, 1);\n\t}\n\tfor (i = 0; i < N; i += 1) {\n\t\tj = 0; m = i;\n\t\tfor (k = 0; k < lg; k += 1) {\n\t\t\tj = j * 2 + (m % 2);\n\t\t\tm = floor(m / 2);\n\t\t}\n\t\tpoke(rev, j, i);\n\t}\n\tfor (i = 0; i < 128; i += 1) {\n\t\tpoke(ht, peek(H, HB + i, 0), i, 0);\n\t\tpoke(ht, peek(H, HB + i, 1), i, 1);\n\t}\n\tfor (i = 0; i < 256; i += 1) {\n\t\tpoke(xh, 0, i);\n\t}\n\tfor (i = 0; i < KM * (BM + 1) * 2; i += 1) {\n\t\tpoke(mfdl, 0, i);\n\t}\n\tfor (i = 0; i < (BM + 1) * 2; i += 1) {\n\t\tpoke(macc, 0, i, 0);\n\t\tpoke(macc, 0, i, 1);\n\t}\n\tfor (i = 0; i < BM; i += 1) {\n\t\tpoke(moutb, 0, i, 0);\n\t\tpoke(moutb, 0, i, 1);\n\t}\n\tfor (i = 0; i < 3 * B; i += 1) {\n\t\tpoke(tring, 0, i);\n\t}\n\tfor (i = 0; i < KS * (B + 1) * 2; i += 1) {\n\t\tpoke(tfdl, 0, i);\n\t}\n\tfor (i = 0; i < (B + 1) * 2; i += 1) {\n\t\tpoke(tacc, 0, i, 0); poke(tacc, 0, i, 1); poke(tacc, 0, i, 2); poke(tacc, 0, i, 3);\n\t}\n\tfor (i = 0; i < B; i += 1) {\n\t\tpoke(toutb, 0, i, 0); poke(toutb, 0, i, 1); poke(toutb, 0, i, 2); poke(toutb, 0, i, 3);\n\t}\n\tfor (i = 0; i < N2 / 2; i += 1) {\n\t\tpoke(tw2, cos(twopi * i / N2), i, 0);\n\t\tpoke(tw2, sin(twopi * i / N2), i, 1);\n\t}\n\tfor (i = 0; i < N2; i += 1) {\n\t\tj = 0; m = i;\n\t\tfor (k = 0; k < lg2; k += 1) {\n\t\t\tj = j * 2 + (m % 2);\n\t\t\tm = floor(m / 2);\n\t\t}\n\t\tpoke(rev2, j, i);\n\t}\n\tfor (i = 0; i < 3 * B2; i += 1) {\n\t\tpoke(fring, 0, i);\n\t}\n\tfor (i = 0; i < KS2 * (B2 + 1) * 2; i += 1) {\n\t\tpoke(ffdl, 0, i);\n\t}\n\tfor (i = 0; i < (B2 + 1) * 2; i += 1) {\n\t\tpoke(facc, 0, i, 0); poke(facc, 0, i, 1); poke(facc, 0, i, 2); poke(facc, 0, i, 3);\n\t}\n\tfor (i = 0; i < B2; i += 1) {\n\t\tpoke(foutb, 0, i, 0); poke(foutb, 0, i, 1); poke(foutb, 0, i, 2); poke(foutb, 0, i, 3);\n\t}\n\tfor (q = 0; q < (N / 2) * lg; q += 1) {\n\t\ts = floor(q / (N / 2));\n\t\tr = q - s * (N / 2);\n\t\thalf = pow(2, s);\n\t\tgrp = floor(r / half);\n\t\tkk = r - grp * half;\n\t\tia = grp * 2 * half + kk;\n\t\tpoke(btab, ia, q, 0);\n\t\tpoke(btab, ia + half, q, 1);\n\t\tpoke(btab, kk * (N / (2 * half)), q, 2);\n\t}\n\tfor (q = 0; q < (N2 / 2) * lg2; q += 1) {\n\t\ts = floor(q / (N2 / 2));\n\t\tr = q - s * (N2 / 2);\n\t\thalf = pow(2, s);\n\t\tgrp = floor(r / half);\n\t\tkk = r - grp * half;\n\t\tia = grp * 2 * half + kk;\n\t\tpoke(btab2, ia, q, 0);\n\t\tpoke(btab2, ia + half, q, 1);\n\t\tpoke(btab2, kk * (N2 / (2 * half)), q, 2);\n\t}\n\tfor (q = 0; q < (B / 2) * (lg - 1); q += 1) {\n\t\ts = floor(q / (B / 2));\n\t\tr = q - s * (B / 2);\n\t\thalf = pow(2, s);\n\t\tgrp = floor(r / half);\n\t\tkk = r - grp * half;\n\t\tia = grp * 2 * half + kk;\n\t\tpoke(btabh, ia, q, 0);\n\t\tpoke(btabh, ia + half, q, 1);\n\t\tpoke(btabh, kk * (N / (2 * half)), q, 2);\n\t}\n\tfor (i = 0; i < B; i += 1) {\n\t\tj = 0; m = i;\n\t\tfor (k = 0; k < lg - 1; k += 1) {\n\t\t\tj = j * 2 + (m % 2);\n\t\t\tm = floor(m / 2);\n\t\t}\n\t\tpoke(revh, j, i);\n\t}\n\tfor (q = 0; q < (B2 / 2) * (lg2 - 1); q += 1) {\n\t\ts = floor(q / (B2 / 2));\n\t\tr = q - s * (B2 / 2);\n\t\thalf = pow(2, s);\n\t\tgrp = floor(r / half);\n\t\tkk = r - grp * half;\n\t\tia = grp * 2 * half + kk;\n\t\tpoke(btabh2, ia, q, 0);\n\t\tpoke(btabh2, ia + half, q, 1);\n\t\tpoke(btabh2, kk * (N2 / (2 * half)), q, 2);\n\t}\n\tfor (i = 0; i < B2; i += 1) {\n\t\tj = 0; m = i;\n\t\tfor (k = 0; k < lg2 - 1; k += 1) {\n\t\t\tj = j * 2 + (m % 2);\n\t\t\tm = floor(m / 2);\n\t\t}\n\t\tpoke(revh2, j, i);\n\t}\n\tfor (i = 0; i < 16; i += 1) {\n\t\tpoke(p2, pow(2, i), i);\n\t}\n\txw = 0; mcnt = 0; mpos = 0; tcnt = 0; tblk = 0; tpos = 0; fstart = 0; bank = 0;\n\tfcnt = 0; fblk = 0; fpos = 0; ffst = 0; fbank = 0; zrun = 0;\n\tinitB = B;\n\tinitK = K;\n\tinitK2 = K2;\n}\n\nx = on ? in1 : 0;\nx = abs(x) < 1e-10 ? 0 : x;        // exact zeros let the idle state below be exact\nzrun = x == 0 ? min(zrun + 1, 100000000) : 0;\nbusy = on && zrun < (KF + 6) * B2 + 4 * B + 256;\nhl = 0; hr = 0; ml = 0; mr = 0; tl = 0; trr = 0; fl = 0; frr = 0;\n\nif (busy > 0) {\n// ---------------- HEAD: direct FIR, taps 0..127 ----------------\npoke(xh, x, xw);\npoke(xh, x, xw + 128);\npoke(ht, peek(H, HB + xw, 0), xw, 0);       // head taps live in Data (cheaper reads); one is refreshed from H per sample\npoke(ht, peek(H, HB + xw, 1), xw, 1);\nfor (i = 0; i < 128; i += 1) {\n\tv = peek(xh, xw + 128 - i);\n\thl += v * peek(ht, i, 0);\n\thr += v * peek(ht, i, 1);\n}\nxw = (xw + 1) % 128;\n\n// ---------------- MID: 64-sample uniform partitions ----------------\nc = mcnt;\npoke(minb, x, BM + c);\nml = peek(moutb, c, 0);\nmr = peek(moutb, c, 1);\nb0 = floor(c * (BM + 1) / BM);\nb1 = floor((c + 1) * (BM + 1) / BM);\nfor (b = b0; b < b1; b += 1) {\n\tsl0 = 0; sl1 = 0; sr0 = 0; sr1 = 0;\n\tfor (k = 0; k < KM; k += 1) {\n\t\tfb = ((mpos + k) % KM) * (BM + 1) * 2 + 2 * b;\n\t\thb = HB + 128 + k * (BM + 1) * 2 + 2 * b;\n\t\txr = peek(mfdl, fb);\n\t\txi = peek(mfdl, fb + 1);\n\t\thlr = peek(H, hb, 0);\n\t\thli = peek(H, hb + 1, 0);\n\t\thrr = peek(H, hb, 1);\n\t\thri = peek(H, hb + 1, 1);\n\t\tsl0 += xr * hlr - xi * hli;\n\t\tsl1 += xr * hli + xi * hlr;\n\t\tsr0 += xr * hrr - xi * hri;\n\t\tsr1 += xr * hri + xi * hrr;\n\t}\n\tpoke(macc, sl0, 2 * b, 0);\n\tpoke(macc, sl1, 2 * b + 1, 0);\n\tpoke(macc, sr0, 2 * b, 1);\n\tpoke(macc, sr1, 2 * b + 1, 1);\n}\nif (c >= BM - 1) {\n\t// inverse: Z = L + iR (both spectra Hermitian), one complex IFFT -> re = l, im = r\n\tfor (i = 0; i < NM; i += 1) {\n\t\tb = i <= BM ? i : NM - i;\n\t\talr = peek(macc, 2 * b, 0); ali = peek(macc, 2 * b + 1, 0);\n\t\tarr = peek(macc, 2 * b, 1); ari = peek(macc, 2 * b + 1, 1);\n\t\tif (i <= BM) {\n\t\t\ttr = alr - ari; ti = ali + arr;\n\t\t} else {\n\t\t\ttr = alr + ari; ti = arr - ali;\n\t\t}\n\t\tj = peek(mrev, i);\n\t\tpoke(mre, tr, j); poke(mim, ti, j);\n\t}\n\tfor (i = 0; i < (BM + 1) * 2; i += 1) {\n\t\tpoke(macc, 0, i, 0);\n\t\tpoke(macc, 0, i, 1);\n\t}\n\thalf = 1;\n\twhile (half < NM) {\n\t\tfor (i = 0; i < NM; i += 2 * half) {\n\t\t\tfor (kk = 0; kk < half; kk += 1) {\n\t\t\t\ttix = kk * (NM / (2 * half));\n\t\t\t\twr = peek(mtw, tix, 0);\n\t\t\t\twi = peek(mtw, tix, 1);\n\t\t\t\tia = i + kk; ib = ia + half;\n\t\t\t\tpr = peek(mre, ib); pi2 = peek(mim, ib);\n\t\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\t\tur = peek(mre, ia); ui = peek(mim, ia);\n\t\t\t\tpoke(mre, ur + vr, ia); poke(mim, ui + vi, ia);\n\t\t\t\tpoke(mre, ur - vr, ib); poke(mim, ui - vi, ib);\n\t\t\t}\n\t\t}\n\t\thalf *= 2;\n\t}\n\tfor (b = 0; b < BM; b += 1) {\n\t\tpoke(moutb, fixdenorm(peek(mre, BM + b) / NM), b, 0);\n\t\tpoke(moutb, fixdenorm(peek(mim, BM + b) / NM), b, 1);\n\t}\n\t// forward: newest 128-sample frame\n\tfor (i = 0; i < NM; i += 1) {\n\t\tj = peek(mrev, i);\n\t\tpoke(mre, peek(minb, i), j); poke(mim, 0, j);\n\t}\n\thalf = 1;\n\twhile (half < NM) {\n\t\tfor (i = 0; i < NM; i += 2 * half) {\n\t\t\tfor (kk = 0; kk < half; kk += 1) {\n\t\t\t\ttix = kk * (NM / (2 * half));\n\t\t\t\twr = peek(mtw, tix, 0);\n\t\t\t\twi = -peek(mtw, tix, 1);\n\t\t\t\tia = i + kk; ib = ia + half;\n\t\t\t\tpr = peek(mre, ib); pi2 = peek(mim, ib);\n\t\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\t\tur = peek(mre, ia); ui = peek(mim, ia);\n\t\t\t\tpoke(mre, ur + vr, ia); poke(mim, ui + vi, ia);\n\t\t\t\tpoke(mre, ur - vr, ib); poke(mim, ui - vi, ib);\n\t\t\t}\n\t\t}\n\t\thalf *= 2;\n\t}\n\tmpos = (mpos - 1 + KM) % KM;\n\tbase = mpos * (BM + 1) * 2;\n\tfor (b = 0; b <= BM; b += 1) {\n\t\tpoke(mfdl, peek(mre, b), base + 2 * b);\n\t\tpoke(mfdl, peek(mim, b), base + 2 * b + 1);\n\t}\n\tfor (b = 0; b < BM; b += 1) {\n\t\tpoke(minb, peek(minb, BM + b), b);\n\t}\n\tmcnt = 0;\n} else {\n\tmcnt = c + 1;\n}\n\n// ---------------- TAIL: B-sample partitions, pipelined ----------------\nc = tcnt;\npoke(tring, x, tblk * B + c);\nab = bank;                         // accumulator being filled this block (MAC)\nwb = 1 - bank;                     // accumulator being transformed (inverse) / output written\ntl = peek(toutb, c, 2 * bank);\ntrr = peek(toutb, c, 2 * bank + 1);\n\nif (KT > 0) {\n\t// (a) forward FFT of the frame captured at the last boundary, units u0..u1-1\n\tu0 = floor(c * UF / B);\n\tu1 = floor((c + 1) * UF / B);\n\tfor (u = u0; u < u1; u += 1) {\n\t\tif (u < B) {\n\t\t\tj = peek(revh, u);\n\t\t\tpoke(fre, peek(tring, (fstart + 2 * u) % (3 * B)), j);\n\t\t\tpoke(fim, peek(tring, (fstart + 2 * u + 1) % (3 * B)), j);\n\t\t} else if (u < B + (B / 2) * (lg - 1)) {\n\t\t\tq = u - B;\n\t\t\tia = peek(btabh, q, 0); ib = peek(btabh, q, 1); tix = peek(btabh, q, 2);\n\t\t\twr = peek(tw, tix, 0);\n\t\t\twi = -peek(tw, tix, 1);\n\t\t\tpr = peek(fre, ib); pi2 = peek(fim, ib);\n\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\tur = peek(fre, ia); ui = peek(fim, ia);\n\t\t\tpoke(fre, ur + vr, ia); poke(fim, ui + vi, ia);\n\t\t\tpoke(fre, ur - vr, ib); poke(fim, ui - vi, ib);\n\t\t} else {\n\t\t\t// real-input unpack: X[k] = E[k] + W^k O[k] from the half-size complex transform Z\n\t\t\tb = u - B - (B / 2) * (lg - 1);\n\t\t\tbase = ((tpos - 1 + KS) % KS) * (B + 1) * 2;      // the spare slot\n\t\t\tif (b == 0 || b == B) {\n\t\t\t\tur = peek(fre, 0); ui = peek(fim, 0);\n\t\t\t\ttr = b == 0 ? ur + ui : ur - ui;\n\t\t\t\tti = 0;\n\t\t\t} else {\n\t\t\t\tar = peek(fre, b); ai = peek(fim, b);\n\t\t\t\tbr = peek(fre, B - b); bi = -peek(fim, B - b);\n\t\t\t\ter = 0.5 * (ar + br); ei = 0.5 * (ai + bi);\n\t\t\t\torr = 0.5 * (ai - bi); oi = -0.5 * (ar - br);\n\t\t\t\twr = peek(tw, b, 0); wi = -peek(tw, b, 1);\n\t\t\t\ttr = er + orr * wr - oi * wi;\n\t\t\t\tti = ei + orr * wi + oi * wr;\n\t\t\t}\n\t\t\tpoke(tfdl, tr, base + 2 * b);\n\t\t\tpoke(tfdl, ti, base + 2 * b + 1);\n\t\t}\n\t}\n\t// (b) multiply-accumulate partitions k0..k1-1 into accumulator ab\n\tb0 = floor(c * (B + 1) / B);\n\tb1 = floor((c + 1) * (B + 1) / B);\n\tfor (b = b0; b < b1; b += 1) {\n\t\tsl0 = 0; sl1 = 0; sr0 = 0; sr1 = 0;\n\t\tfor (k = 0; k < KT; k += 1) {\n\t\t\tfb = ((tpos + k) % KS) * (B + 1) * 2 + 2 * b;\n\t\t\thb = HB + offT + k * (B + 1) * 2 + 2 * b;\n\t\t\txr = peek(tfdl, fb);\n\t\t\txi = peek(tfdl, fb + 1);\n\t\t\thlr = peek(H, hb, 0);\n\t\t\thli = peek(H, hb + 1, 0);\n\t\t\thrr = peek(H, hb, 1);\n\t\t\thri = peek(H, hb + 1, 1);\n\t\t\tsl0 += xr * hlr - xi * hli;\n\t\t\tsl1 += xr * hli + xi * hlr;\n\t\t\tsr0 += xr * hrr - xi * hri;\n\t\t\tsr1 += xr * hri + xi * hrr;\n\t\t}\n\t\tpoke(tacc, sl0, 2 * b, 2 * ab);\n\t\tpoke(tacc, sl1, 2 * b + 1, 2 * ab);\n\t\tpoke(tacc, sr0, 2 * b, 2 * ab + 1);\n\t\tpoke(tacc, sr1, 2 * b + 1, 2 * ab + 1);\n\t}\n\t// (c) inverse FFT of accumulator wb (filled last block) into output bank wb\n\tu0 = floor(c * UI / B);\n\tu1 = floor((c + 1) * UI / B);\n\tfor (u = u0; u < u1; u += 1) {\n\t\tif (u < N) {\n\t\t\tb = u <= B ? u : N - u;\n\t\t\talr = peek(tacc, 2 * b, 2 * wb); ali = peek(tacc, 2 * b + 1, 2 * wb);\n\t\t\tarr = peek(tacc, 2 * b, 2 * wb + 1); ari = peek(tacc, 2 * b + 1, 2 * wb + 1);\n\t\t\tif (u <= B) {\n\t\t\t\ttr = alr - ari; ti = ali + arr;\n\t\t\t} else {\n\t\t\t\ttr = alr + ari; ti = arr - ali;\n\t\t\t}\n\t\t\tpoke(ire, tr, peek(rev, u)); poke(iim, ti, peek(rev, u));\n\t\t} else if (u < N + B + 1) {\n\t\t\tb = u - N;\n\t\t\tpoke(tacc, 0, 2 * b, 2 * wb); poke(tacc, 0, 2 * b + 1, 2 * wb);\n\t\t\tpoke(tacc, 0, 2 * b, 2 * wb + 1); poke(tacc, 0, 2 * b + 1, 2 * wb + 1);\n\t\t} else if (u < N + B + 1 + (N / 2) * lg) {\n\t\t\tq = u - N - B - 1;\n\t\t\tia = peek(btab, q, 0); ib = peek(btab, q, 1); tix = peek(btab, q, 2);\n\t\t\twr = peek(tw, tix, 0);\n\t\t\twi = peek(tw, tix, 1);\n\t\t\tpr = peek(ire, ib); pi2 = peek(iim, ib);\n\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\tur = peek(ire, ia); ui = peek(iim, ia);\n\t\t\tpoke(ire, ur + vr, ia); poke(iim, ui + vi, ia);\n\t\t\tpoke(ire, ur - vr, ib); poke(iim, ui - vi, ib);\n\t\t} else {\n\t\t\tb = u - N - B - 1 - (N / 2) * lg;\n\t\t\tpoke(toutb, fixdenorm(peek(ire, B + b) / N), b, 2 * wb);\n\t\t\tpoke(toutb, fixdenorm(peek(iim, B + b) / N), b, 2 * wb + 1);\n\t\t}\n\t}\n}\n\nif (c >= B - 1) {\n\t// frame = the two most recent blocks; it stays intact in the 3-block ring\n\t// while the next block is written, which is when (a) reads it\n\tfstart = ((tblk + 2) % 3) * B;\n\ttblk = (tblk + 1) % 3;\n\ttpos = (tpos - 1 + KS) % KS;\n\tbank = 1 - bank;\n\ttcnt = 0;\n} else {\n\ttcnt = c + 1;\n}\n\n// ---------------- FAR: 8B-sample partitions, pipelined (same scheme as TAIL) ----------------\nc2 = fcnt;\npoke(fring, x, fblk * B2 + c2);\nab2 = fbank;                         // accumulator being filled this block (MAC)\nwb2 = 1 - fbank;                     // accumulator being transformed (inverse) / output written\nfl = peek(foutb, c2, 2 * fbank);\nfrr = peek(foutb, c2, 2 * fbank + 1);\n\nif (KF > 0) {\n\t// (a) forward FFT of the frame captured at the last boundary, units u0..u1-1\n\tu0 = floor(c2 * UF2 / B2);\n\tu1 = floor((c2 + 1) * UF2 / B2);\n\tfor (u = u0; u < u1; u += 1) {\n\t\tif (u < B2) {\n\t\t\tj = peek(revh2, u);\n\t\t\tpoke(gre, peek(fring, (ffst + 2 * u) % (3 * B2)), j);\n\t\t\tpoke(gim, peek(fring, (ffst + 2 * u + 1) % (3 * B2)), j);\n\t\t} else if (u < B2 + (B2 / 2) * (lg2 - 1)) {\n\t\t\tq = u - B2;\n\t\t\tia = peek(btabh2, q, 0); ib = peek(btabh2, q, 1); tix = peek(btabh2, q, 2);\n\t\t\twr = peek(tw2, tix, 0);\n\t\t\twi = -peek(tw2, tix, 1);\n\t\t\tpr = peek(gre, ib); pi2 = peek(gim, ib);\n\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\tur = peek(gre, ia); ui = peek(gim, ia);\n\t\t\tpoke(gre, ur + vr, ia); poke(gim, ui + vi, ia);\n\t\t\tpoke(gre, ur - vr, ib); poke(gim, ui - vi, ib);\n\t\t} else {\n\t\t\t// real-input unpack: X[k] = E[k] + W^k O[k] from the half-size complex transform Z\n\t\t\tb = u - B2 - (B2 / 2) * (lg2 - 1);\n\t\t\tbase = ((fpos - 1 + KS2) % KS2) * (B2 + 1) * 2;      // the spare slot\n\t\t\tif (b == 0 || b == B2) {\n\t\t\t\tur = peek(gre, 0); ui = peek(gim, 0);\n\t\t\t\ttr = b == 0 ? ur + ui : ur - ui;\n\t\t\t\tti = 0;\n\t\t\t} else {\n\t\t\t\tar = peek(gre, b); ai = peek(gim, b);\n\t\t\t\tbr = peek(gre, B2 - b); bi = -peek(gim, B2 - b);\n\t\t\t\ter = 0.5 * (ar + br); ei = 0.5 * (ai + bi);\n\t\t\t\torr = 0.5 * (ai - bi); oi = -0.5 * (ar - br);\n\t\t\t\twr = peek(tw2, b, 0); wi = -peek(tw2, b, 1);\n\t\t\t\ttr = er + orr * wr - oi * wi;\n\t\t\t\tti = ei + orr * wi + oi * wr;\n\t\t\t}\n\t\t\tpoke(ffdl, tr, base + 2 * b);\n\t\t\tpoke(ffdl, ti, base + 2 * b + 1);\n\t\t}\n\t}\n\t// (b) multiply-accumulate partitions k0..k1-1 into accumulator ab2\n\tb0 = floor(c2 * (B2 + 1) / B2);\n\tb1 = floor((c2 + 1) * (B2 + 1) / B2);\n\tfor (b = b0; b < b1; b += 1) {\n\t\tsl0 = 0; sl1 = 0; sr0 = 0; sr1 = 0;\n\t\tfor (k = 0; k < KF; k += 1) {\n\t\t\tfb = ((fpos + k) % KS2) * (B2 + 1) * 2 + 2 * b;\n\t\t\thb = HB + offF + k * (B2 + 1) * 2 + 2 * b;\n\t\t\txr = peek(ffdl, fb);\n\t\t\txi = peek(ffdl, fb + 1);\n\t\t\thlr = peek(H, hb, 0);\n\t\t\thli = peek(H, hb + 1, 0);\n\t\t\thrr = peek(H, hb, 1);\n\t\t\thri = peek(H, hb + 1, 1);\n\t\t\tsl0 += xr * hlr - xi * hli;\n\t\t\tsl1 += xr * hli + xi * hlr;\n\t\t\tsr0 += xr * hrr - xi * hri;\n\t\t\tsr1 += xr * hri + xi * hrr;\n\t\t}\n\t\tpoke(facc, sl0, 2 * b, 2 * ab2);\n\t\tpoke(facc, sl1, 2 * b + 1, 2 * ab2);\n\t\tpoke(facc, sr0, 2 * b, 2 * ab2 + 1);\n\t\tpoke(facc, sr1, 2 * b + 1, 2 * ab2 + 1);\n\t}\n\t// (c2) inverse FFT of accumulator wb2 (filled last block) into output bank wb2\n\tu0 = floor(c2 * UI2 / B2);\n\tu1 = floor((c2 + 1) * UI2 / B2);\n\tfor (u = u0; u < u1; u += 1) {\n\t\tif (u < N2) {\n\t\t\tb = u <= B2 ? u : N2 - u;\n\t\t\talr = peek(facc, 2 * b, 2 * wb2); ali = peek(facc, 2 * b + 1, 2 * wb2);\n\t\t\tarr = peek(facc, 2 * b, 2 * wb2 + 1); ari = peek(facc, 2 * b + 1, 2 * wb2 + 1);\n\t\t\tif (u <= B2) {\n\t\t\t\ttr = alr - ari; ti = ali + arr;\n\t\t\t} else {\n\t\t\t\ttr = alr + ari; ti = arr - ali;\n\t\t\t}\n\t\t\tpoke(hre, tr, peek(rev2, u)); poke(him, ti, peek(rev2, u));\n\t\t} else if (u < N2 + B2 + 1) {\n\t\t\tb = u - N2;\n\t\t\tpoke(facc, 0, 2 * b, 2 * wb2); poke(facc, 0, 2 * b + 1, 2 * wb2);\n\t\t\tpoke(facc, 0, 2 * b, 2 * wb2 + 1); poke(facc, 0, 2 * b + 1, 2 * wb2 + 1);\n\t\t} else if (u < N2 + B2 + 1 + (N2 / 2) * lg2) {\n\t\t\tq = u - N2 - B2 - 1;\n\t\t\tia = peek(btab2, q, 0); ib = peek(btab2, q, 1); tix = peek(btab2, q, 2);\n\t\t\twr = peek(tw2, tix, 0);\n\t\t\twi = peek(tw2, tix, 1);\n\t\t\tpr = peek(hre, ib); pi2 = peek(him, ib);\n\t\t\tvr = pr * wr - pi2 * wi;\n\t\t\tvi = pr * wi + pi2 * wr;\n\t\t\tur = peek(hre, ia); ui = peek(him, ia);\n\t\t\tpoke(hre, ur + vr, ia); poke(him, ui + vi, ia);\n\t\t\tpoke(hre, ur - vr, ib); poke(him, ui - vi, ib);\n\t\t} else {\n\t\t\tb = u - N2 - B2 - 1 - (N2 / 2) * lg2;\n\t\t\tpoke(foutb, fixdenorm(peek(hre, B2 + b) / N2), b, 2 * wb2);\n\t\t\tpoke(foutb, fixdenorm(peek(him, B2 + b) / N2), b, 2 * wb2 + 1);\n\t\t}\n\t}\n}\n\nif (c2 >= B2 - 1) {\n\t// frame = the two most recent blocks; it stays intact in the 3-block ring\n\t// while the next block is written, which is when (a) reads it\n\tffst = ((fblk + 2) % 3) * B2;\n\tfblk = (fblk + 1) % 3;\n\tfpos = (fpos - 1 + KS2) % KS2;\n\tfbank = 1 - fbank;\n\tfcnt = 0;\n} else {\n\tfcnt = c2 + 1;\n}\n\n} else {\n\t// idle: keep the clocks running so the pipelines stay in phase; every buffer is zero\n\ttcnt = tcnt >= B - 1 ? 0 : tcnt + 1;\n\tmcnt = mcnt >= BM - 1 ? 0 : mcnt + 1;\n\tfcnt = fcnt >= B2 - 1 ? 0 : fcnt + 1;\n}\n\nout1 = on ? hl + ml + tl + fl : 0;\nout2 = on ? hr + mr + trr + frr : 0;",
         "fontface": 0,
         "fontname": "<Monospaced>",
         "fontsize": 11,
         "numinlets": 1,
         "numoutlets": 2,
         "outlettype": [
          "",
          ""
         ],
         "patching_rect": [
          20,
          60,
          700,
          600
         ]
        }
       },
       {
        "box": {
         "id": "obj-2",
         "maxclass": "newobj",
         "text": "in 1",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          20,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-3",
         "maxclass": "newobj",
         "text": "out 1",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          20,
          680,
          45,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-4",
         "maxclass": "newobj",
         "text": "out 2",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          100,
          680,
          45,
          22
         ]
        }
       }
      ],
      "lines": [
       {
        "patchline": {
         "source": [
          "obj-2",
          0
         ],
         "destination": [
          "obj-1",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          0
         ],
         "destination": [
          "obj-3",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          1
         ],
         "destination": [
          "obj-4",
          0
         ]
        }
       }
      ]
     },
     "varname": "ech_conv"
    }
   },
   {
    "box": {
     "id": "obj-4",
     "maxclass": "newobj",
     "numinlets": 5,
     "numoutlets": 3,
     "outlettype": [
      "signal",
      "signal",
      "signal"
     ],
     "patching_rect": [
      40,
      320,
      260,
      22
     ],
     "text": "gen~",
     "patcher": {
      "fileversion": 1,
      "appversion": {
       "major": 8,
       "minor": 6,
       "revision": 0,
       "architecture": "x64",
       "modernui": 1
      },
      "classnamespace": "dsp.gen",
      "rect": [
       50,
       50,
       760,
       740
      ],
      "boxes": [
       {
        "box": {
         "id": "obj-1",
         "maxclass": "codebox",
         "code": "// ECHOLIVITY gen~ BACK\n// Port of reference/engine.py: spring_process(), engine routing,\n// output_stage().\n// in1 dry L, in2 dry R, in3 engine input e (from FRONT),\n// in4 convolution L, in5 convolution R\n// out1 L, out2 R, out3 spring->IR send (-> tapin~, Model>IR only)\n// gen~ rule: function definitions must come before every other statement\n\nasym(x, k, b) {\n\ttb = tanh(k * b);\n\ts2 = 1 - tb * tb;\n\treturn (tanh(k * (x + b)) - tb) / (k * s2);\n}\n\nopc(fc) {\n\treturn 1 - exp(-twopi * fc / samplerate);\n}\n\nParam decay(2.0, min=0.3, max=8);\nParam damping(0.8, min=0, max=1);\nParam boing(0.4, min=0, max=1);\nParam tension(0.44, min=0, max=1);\nParam dispersion(0.55, min=0, max=1);\nParam resonance(0.35, min=0, max=1);\nParam movement(0.3, min=0, max=1);\nParam modulation(0.15, min=0, max=1);\nParam engine_mode(2, min=0, max=4);\nParam ir_level(0, min=-24, max=6);\nParam model_level(0, min=-24, max=6);\nParam blend(0.5, min=0, max=1);\nParam tone(0, min=-1, max=1);\nParam width(1, min=0, max=2);\nParam drive(0.25, min=0, max=1);\nParam drywet(0.35, min=0, max=1);   // Live parameter 'Mix' (gen~ reserves the name mix)\nParam output(0, min=-24, max=6);\nParam have_ir(0, min=0, max=1);            // set by ir_loader.js\nParam kick(0, min=0, max=1000000000);      // KICK button counter (see FRONT)\nParam kick_strength(0.7, min=0, max=1);\n\nDelay sp0(12000);\nDelay sp1(12000);\nData ap(256, 2);          // 64 stages x Kmax 4, per spring\nData st(64);              // misc state, see indices below\n// spring kick (reference kick_gen): samples since kick, strength, thump phase, LCG B, splash filters\nHistory kprev(0);\nHistory kn(1000000000);\nHistory ka(0);\nHistory kph(0);\nHistory krb(67890);\nHistory ksh(0);\nHistory kb1(0);\nHistory kb2(0);\nHistory kb3(0);\nHistory ksl(0);\n\n// state indices\n// 0,1 delay smooth  2 g smooth  3 hp  4 lp  5 envf  6 envs  7 swx  8 swv  9 slap\n// 10,11 wob  12,13 wob2  14 lfo  15,16 damp  17-20 peak tdf2  21,22 splash\n// 23-26 out dc  27 api  39-43,50 output  44 init  45-49 gain smooth  51-56,58,59 tank/recovery\n\n\n// gen~ scoping: declare variables used inside loops/ifs at the top level\ni = 0; idx = 0; wd0 = 0; wa = 0; wd1 = 0; wb = 0; gi = 0; gm = 0;\nkt = 0; kf = 0; ksn = 0; kth = 0; kenv = 0; khit = 0; knz = 0; knb = 0; kcl = 0;\n\nmode = floor(engine_mode + 0.5);\nserial = mode >= 3 ? 1 : 0;\n\n// ---------------- parameter smoothing (20 ms) ----------------\nsm = 1 - exp(-1 / (0.02 * samplerate));\nirg_t = pow(10, ir_level / 20);\nmdg_t = pow(10, model_level / 20);\nirg = st.peek(45) + sm * (irg_t - st.peek(45));     st.poke(irg, 45);\nmdg = st.peek(46) + sm * (mdg_t - st.peek(46));     st.poke(mdg, 46);\nbl = st.peek(47) + sm * (blend - st.peek(47));      st.poke(bl, 47);\nmx = st.peek(48) + sm * (drywet - st.peek(48));        st.poke(mx, 48);\ngo_t = pow(10, output / 20);\ngo = st.peek(49) + sm * (go_t - st.peek(49));       st.poke(go, 49);\n\n// ---------------- spring model ----------------\nK = max(1, floor(samplerate / 22050 + 0.5));\ndec = decay * (serial ? 0.3 : 1);\na0 = -(0.45 + 0.35 * dispersion);\n// spring geometry: Fisher K-10 manual, one-way 29 / 37 ms (tension 0.44)\nloop_s = 0.08 - 0.05 * tension;\nratio = 37 / 29;\nap_dc = 64 * K * (1 - a0) / (1 + a0);\n// effective loop time at 400 Hz (the cascade delays lows far more than mids)\ncw = cos(K * twopi * 400 / samplerate);\ntdl_lo = K * (1 - a0 * a0) / (1 + 2 * a0 * cw + a0 * a0);\nloop_eff = (max(loop_s * samplerate - ap_dc, 8) + 64 * tdl_lo) / samplerate;\ng_t = pow(10, -3 * loop_eff / (1.15 * dec));\nfr = 900 + 2100 * tension;\ngdb = 60 * loop_eff * 2 * resonance / dec;\nA = pow(10, gdb / 40);\nw0 = twopi * fr / samplerate;\nalpha = sin(w0) / 3;\na0n = 1 + alpha / A;\nb0 = (1 + alpha * A) / a0n;\nb1 = (-2 * cos(w0)) / a0n;\nb2 = (1 - alpha * A) / a0n;\na1 = (-2 * cos(w0)) / a0n;\na2 = (1 - alpha / A) / a0n;\npnorm = 1 / (A * A);\nc_damp = opc(1500 + 9500 * pow(1 - damping, 2));\nout_scale = sqrt(max(1 - g_t * g_t, 0.0001)) * 5.5;\nr_dc = 1 - twopi * 10 / samplerate;\n\n// spring input: IR>Model feeds the convolution output to the springs\ns_in = mode == 3 ? 0.5 * (in4 + in5) * irg : in3;\n\n// tank feed high-passes, Fisher K-10 values (C1/R3 ~300 Hz, C3/R7 59 Hz)\nhpst = st.peek(3) + opc(300) * (s_in - st.peek(3));\nst.poke(fixdenorm(hpst), 3);\nlpst = st.peek(4) + opc(59) * ((s_in - hpst) - st.peek(4));\nst.poke(fixdenorm(lpst), 4);\nxin = (s_in - hpst) - lpst;\n\n// spring kick: mechanical part (thump into the loops, sway kick, clatter, splash)\nif (kick != kprev) {\n\tkprev = kick;\n\tkn = 0;\n\tka = kick_strength;\n\tkph = 0;\n}\nkrb = krb * 1664525 + 1013904223;\nkrb = krb - 4294967296 * floor(krb / 4294967296);\nknb = (krb / 2147483648 - 1) * sqrt(samplerate / 48000);\nkcl = 1 - exp(-twopi * min(1500, 0.45 * samplerate) / samplerate);\nif (kn < 3 * samplerate) {\n\tkt = kn / samplerate;\n\tkb1 = kb1 + (1 - exp(-twopi * 220 / samplerate)) * (knb - kb1);\n\tkb2 = kb2 + kcl * ((knb - kb1) - kb2);\n\tkb3 = kb3 + kcl * (kb2 - kb3);\n\tkf = 50 + 140 * exp(-kt / 0.07);\n\tksn = sin(kph);\n\tkph = kph + twopi * kf / samplerate;\n\tkph = kph > twopi ? kph - twopi : kph;\n\tkth = ka * 0.6 * (2.6 * exp(-kt / 0.04) * kb3 + 0.33 * exp(-kt / 0.11) * ksn);\n\tkenv = ka * exp(-kt / 0.6);\n\tkhit = kn == 0 ? ka : 0;\n\tknz = knb;\n\tkn = kn + 1;\n}\n\n// transient detector -> slap / sway\nax = abs(s_in);\nenvf = st.peek(5) + opc(1 / (twopi * 0.001)) * (ax - st.peek(5));\nenvs = st.peek(6) + opc(1 / (twopi * 0.06)) * (ax - st.peek(6));\nst.poke(fixdenorm(envf), 5);\nst.poke(fixdenorm(envs), 6);\ntr = max(envf - 1.5 * envs, 0);\nhit = min(tr * 8, 1);\nif ((noise() + 1) * 0.5 < movement * 0.4 / samplerate) {\n\thit = max(hit, 0.3 + 0.2 * (noise() + 1));\n}\nhit = max(hit, khit);\nbk = max(boing, kenv);\nslap = max(st.peek(9) * exp(-1 / (0.12 * samplerate)), hit);\nst.poke(fixdenorm(slap), 9);\nw_sw = twopi * 6 / samplerate;\nr_sw = exp(-1 / (0.4 * samplerate));\nsx = st.peek(7);\nsv = st.peek(8);\nnx = r_sw * (cos(w_sw) * sx - sin(w_sw) * sv) + hit * 0.02 + khit * 0.06;\nnv = r_sw * (sin(w_sw) * sx + cos(w_sw) * sv);\nst.poke(fixdenorm(nx), 7);\nst.poke(fixdenorm(nv), 8);\nsway = clamp(nx * 10, -1, 1);\n\nlfo = st.peek(14) + twopi * (0.2 + 0.9 * modulation) / samplerate;\nlfo = lfo > twopi ? lfo - twopi : lfo;\nst.poke(lfo, 14);\n\ng = st.peek(2) + sm * (g_t - st.peek(2));\nst.poke(g, 2);\n\nnz = noise();\nsp_h = st.peek(21) + opc(2500) * (nz - st.peek(21));\nst.poke(fixdenorm(sp_h), 21);\nsp_l = st.peek(22) + opc(6000) * ((nz - sp_h) - st.peek(22));\nst.poke(fixdenorm(sp_l), 22);\nsplash = sp_l * boing * slap * envs * 1.5;\nkh1 = ksh + opc(2500) * (knz - ksh);\nksh = fixdenorm(kh1);\nkl1 = ksl + opc(6000) * ((knz - kh1) - ksl);\nksl = fixdenorm(kl1);\nsplash = splash + kl1 * kenv * kenv * 0.15;\n\nc_wob = opc(0.7);\nw0a = st.peek(10) + c_wob * (noise() - st.peek(10));\nw1a = st.peek(11) + c_wob * (noise() - st.peek(11));\nst.poke(fixdenorm(w0a), 10);\nst.poke(fixdenorm(w1a), 11);\nw0b = st.peek(12) + c_wob * (w0a - st.peek(12));\nw1b = st.peek(13) + c_wob * (w1a - st.peek(13));\nst.poke(fixdenorm(w0b), 12);\nst.poke(fixdenorm(w1b), 13);\n\nmod0 = 1 + 0.006 * movement * w0b * 40 + 0.004 * modulation * sin(lfo) + 0.03 * bk * sway;\nmod1 = 1 + 0.006 * movement * w1b * 40 + 0.004 * modulation * sin(lfo + 0.5 * pi) - 0.024 * bk * sway;\ndt0 = clamp(loop_s * samplerate * mod0 - ap_dc, 8, 11990);\ndt1 = clamp(loop_s * ratio * samplerate * mod1 - ap_dc, 8, 11990);\ninit = st.peek(44);\nd0 = init < 0.5 ? dt0 : st.peek(0) + sm * (dt0 - st.peek(0));\nd1 = init < 0.5 ? dt1 : st.peek(1) + sm * (dt1 - st.peek(1));\nst.poke(d0, 0);\nst.poke(d1, 1);\nst.poke(1, 44);\n\n// read. In gen~, Delay.read(t) before this tick's write gives a delay of t - 1 samples\n// (one less than assumed before), so the reference's delay t is gen~'s read(t + 2).\n// Measured in Live 12 / Max 9 (QA step 3, 4 Dec 2026): with \"+ 1\" every loop was one\n// sample short; a translator offset of exactly 1 reproduced the bounce (corr 1.0000).\ny0 = sp0.read(d0 + 2, interp=\"cubic\");\ny1 = sp1.read(d1 + 2, interp=\"cubic\");\n// output transducer: one-way = half round trip incl. half the dispersion\ncw1 = cos(K * twopi * 1000 / samplerate);\nap_1k = 64 * K * (1 - a0 * a0) / (1 + 2 * a0 * cw1 + a0 * a0);\no0 = sp0.read(max(1, 0.5 * (d0 - ap_1k)) + 2, interp=\"cubic\");\no1 = sp1.read(max(1, 0.5 * (d1 - ap_1k)) + 2, interp=\"cubic\");\ncth = cos(0.12);\nsth = sin(0.12);\nc0 = cth * y0 + sth * y1;\nc1 = -sth * y0 + cth * y1;\n\na_mod = max(a0 * (1 + 0.04 * movement * w0b * 40), -0.9);\napi = st.peek(27);\nthr = max(1 - 0.7 * max(boing * slap, 0.6 * kenv), 0.25);\n\nv0 = xin + g * c0 + splash + kth;\nv1 = xin + g * c1 + splash - kth * 0.8;\nfor (i = 0; i < 64; i += 1) {\n\tidx = i * 4 + api;\n\twd0 = ap.peek(idx, 0);\n\twa = v0 - a_mod * wd0;\n\tv0 = a_mod * wa + wd0;\n\tap.poke(fixdenorm(wa), idx, 0);\n\twd1 = ap.peek(idx, 1);\n\twb = v1 - a_mod * wd1;\n\tv1 = a_mod * wb + wd1;\n\tap.poke(fixdenorm(wb), idx, 1);\n}\nst.poke(api + 1 >= K ? 0 : api + 1, 27);\n\ndm0 = st.peek(15) + c_damp * (v0 - st.peek(15));\ndm1 = st.peek(16) + c_damp * (v1 - st.peek(16));\nst.poke(fixdenorm(dm0), 15);\nst.poke(fixdenorm(dm1), 16);\n\nyb0 = b0 * dm0 + st.peek(17);\nst.poke(fixdenorm(b1 * dm0 - a1 * yb0 + st.peek(18)), 17);\nst.poke(fixdenorm(b2 * dm0 - a2 * yb0), 18);\nyb1 = b0 * dm1 + st.peek(19);\nst.poke(fixdenorm(b1 * dm1 - a1 * yb1 + st.peek(20)), 19);\nst.poke(fixdenorm(b2 * dm1 - a2 * yb1), 20);\n\nq0 = thr * tanh(yb0 * pnorm / thr);\nq1 = thr * tanh(yb1 * pnorm / thr);\nsp0.write(fixdenorm(q0));\nsp1.write(fixdenorm(q1));\n\n// output side: tank transducers (fitted to the K-10 IR: HP 200 Hz, 2nd-order LP 8 kHz),\n// then the K-10 recovery amp, which its 680k||12pF feedback makes ~flat (LP 13 kHz)\nc_r1 = opc(200);\nc_r2 = opc(min(8000, 0.45 * samplerate));\nc_r3 = opc(min(13000, 0.45 * samplerate));\nra = st.peek(51) + c_r1 * (o0 - st.peek(51)); st.poke(fixdenorm(ra), 51); o0 = o0 - ra;\nrb = st.peek(52) + c_r2 * (o0 - st.peek(52)); st.poke(fixdenorm(rb), 52); o0 = rb;\nrc = st.peek(53) + c_r2 * (o0 - st.peek(53)); st.poke(fixdenorm(rc), 53); o0 = rc;\nrg = st.peek(58) + c_r3 * (o0 - st.peek(58)); st.poke(fixdenorm(rg), 58); o0 = rg;\nrd = st.peek(54) + c_r1 * (o1 - st.peek(54)); st.poke(fixdenorm(rd), 54); o1 = o1 - rd;\nre2 = st.peek(55) + c_r2 * (o1 - st.peek(55)); st.poke(fixdenorm(re2), 55); o1 = re2;\nrf = st.peek(56) + c_r2 * (o1 - st.peek(56)); st.poke(fixdenorm(rf), 56); o1 = rf;\nrh = st.peek(59) + c_r3 * (o1 - st.peek(59)); st.poke(fixdenorm(rh), 59); o1 = rh;\noo0 = o0 * out_scale;\noo1 = o1 * out_scale;\ndcl = oo0 - st.peek(23) + r_dc * st.peek(24);\nst.poke(oo0, 23);\nst.poke(fixdenorm(dcl), 24);\ndcr = oo1 - st.peek(25) + r_dc * st.peek(26);\nst.poke(oo1, 25);\nst.poke(fixdenorm(dcr), 26);\nsL = dcl * mdg;\nsR = dcr * mdg;\n\n// ---------------- engine routing ----------------\ncL = in4 * irg;\ncR = in5 * irg;\nwL = 0;\nwR = 0;\nif (have_ir < 0.5 && mode != 1) {\n\twL = mode == 0 ? 0 : sL;\n\twR = mode == 0 ? 0 : sR;\n} else if (mode == 0) {\n\twL = cL; wR = cR;\n} else if (mode == 1) {\n\twL = sL; wR = sR;\n} else if (mode == 2) {\n\tgi = cos(0.5 * pi * bl);\n\tgm = sin(0.5 * pi * bl);\n\twL = gi * cL + gm * sL; wR = gi * cR + gm * sR;\n} else if (mode == 3) {\n\twL = (1 - bl) * cL + bl * sL; wR = (1 - bl) * cR + bl * sR;\n} else {\n\twL = (1 - bl) * sL + bl * cL; wR = (1 - bl) * sR + bl * cR;\n}\nout3 = 0.5 * (sL + sR);\n\n// ---------------- output section ----------------\nc_t = opc(900);\ngl = pow(10, -6 * tone / 40);\ngh = pow(10, 6 * tone / 40);\ntl = st.peek(39) + c_t * (wL - st.peek(39)); st.poke(fixdenorm(tl), 39);\ntrr = st.peek(40) + c_t * (wR - st.peek(40)); st.poke(fixdenorm(trr), 40);\nl = tl * gl + (wL - tl) * gh;\nr = trr * gl + (wR - trr) * gh;\nm = 0.5 * (l + r);\ns = 0.5 * (l - r) * width;\nl = asym(m + s, 1 + 2 * drive, 0.1);\nr = asym(m - s, 1 + 2 * drive, 0.1);\nodl = l - st.peek(41) + r_dc * st.peek(42); st.poke(l, 41); st.poke(fixdenorm(odl), 42);\nodr = r - st.peek(43) + r_dc * st.peek(50); st.poke(r, 43); st.poke(fixdenorm(odr), 50);\ngw = sin(0.5 * pi * mx);\ngd = cos(0.5 * pi * mx);\nout1 = (gd * in1 + gw * odl) * go;\nout2 = (gd * in2 + gw * odr) * go;\n",
         "fontface": 0,
         "fontname": "<Monospaced>",
         "fontsize": 11,
         "numinlets": 5,
         "numoutlets": 3,
         "outlettype": [
          "",
          "",
          ""
         ],
         "patching_rect": [
          20,
          60,
          700,
          600
         ]
        }
       },
       {
        "box": {
         "id": "obj-2",
         "maxclass": "newobj",
         "text": "in 1",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          20,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-3",
         "maxclass": "newobj",
         "text": "in 2",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          100,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-4",
         "maxclass": "newobj",
         "text": "in 3",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          180,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-5",
         "maxclass": "newobj",
         "text": "in 4",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          260,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-6",
         "maxclass": "newobj",
         "text": "in 5",
         "numinlets": 0,
         "numoutlets": 1,
         "outlettype": [
          ""
         ],
         "patching_rect": [
          340,
          20,
          40,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-7",
         "maxclass": "newobj",
         "text": "out 1",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          20,
          680,
          45,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-8",
         "maxclass": "newobj",
         "text": "out 2",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          100,
          680,
          45,
          22
         ]
        }
       },
       {
        "box": {
         "id": "obj-9",
         "maxclass": "newobj",
         "text": "out 3",
         "numinlets": 1,
         "numoutlets": 0,
         "patching_rect": [
          180,
          680,
          45,
          22
         ]
        }
       }
      ],
      "lines": [
       {
        "patchline": {
         "source": [
          "obj-2",
          0
         ],
         "destination": [
          "obj-1",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-3",
          0
         ],
         "destination": [
          "obj-1",
          1
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-4",
          0
         ],
         "destination": [
          "obj-1",
          2
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-5",
          0
         ],
         "destination": [
          "obj-1",
          3
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-6",
          0
         ],
         "destination": [
          "obj-1",
          4
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          0
         ],
         "destination": [
          "obj-7",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          1
         ],
         "destination": [
          "obj-8",
          0
         ]
        }
       },
       {
        "patchline": {
         "source": [
          "obj-1",
          2
         ],
         "destination": [
          "obj-9",
          0
         ]
        }
       }
      ]
     },
     "varname": "ech_back"
    }
   },
   {
    "box": {
     "id": "obj-5",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      40,
      420,
      80,
      22
     ],
     "text": "plugout~"
    }
   },
   {
    "box": {
     "id": "obj-6",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "tapconnect"
     ],
     "patching_rect": [
      440,
      380,
      70,
      22
     ],
     "text": "tapin~ 100"
    }
   },
   {
    "box": {
     "id": "obj-7",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      "signal"
     ],
     "patching_rect": [
      440,
      410,
      70,
      22
     ],
     "text": "tapout~ 0"
    }
   },
   {
    "box": {
     "id": "obj-8",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "float",
      "bang"
     ],
     "patching_rect": [
      600,
      160,
      110,
      22
     ],
     "text": "buffer~ ---echIR"
    }
   },
   {
    "box": {
     "id": "obj-9",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "float",
      "bang"
     ],
     "patching_rect": [
      600,
      300,
      120,
      22
     ],
     "text": "buffer~ ---echH 1 2"
    }
   },
   {
    "box": {
     "id": "obj-10",
     "maxclass": "v8.codebox",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      600,
      240,
      260,
      120
     ],
     "code": "// ECHOLIVITY - IR conditioning + partition-spectrum builder for gen~ ech_conv.\n// Mirrors reference/engine.py prepare_ir(): resample -> decay/damping envelope\n// -> energy normalisation -> head FIR + mid/tail partition spectra (zero latency).\n//\n// [js ech_ir_loader.js ---echIR ---echH]\n// inlet messages:  sr <hz>          host sample rate (dspstate~)\n//                  irsr <hz>        sample rate of the loaded IR file (info~)\n//                  decay <s>        damping <0..1>   (debounced recompute)\n//                  load             IR buffer has been (re)filled\n//                  clear            unload IR\n// outlet 0: messages for gen~ (bsize, nparts, have_ir)\n// outlet 1: status text for the UI\n\nautowatch = 1;\ninlets = 1;\noutlets = 2;\n\nvar irName = \"echIR\";\nvar hName = \"echH\";\nfunction names(a, b) { irName = String(a); hName = String(b); }\nvar SR = 48000, IRSR = 48000, DECAY = 2.5, DAMP = 0.35;\nvar MAX_S = 4.0, MAX_PARTS = 400;\nvar loaded = false;\nvar task = new Task(rebuild, this);\nvar rest = new Task(buildRest, this);      // the other sample rates, shortly after the host rate plays\nvar pending = null;\nvar cache = null, cacheKey = \"\";            // resampled IR per rate, reused for decay/damping edits\n\nfunction sr(x) { if (x > 0 && x !== SR) { SR = x; if (RATES.indexOf(x) < 0) schedule(); } }   // standard rates already have a slot\nfunction irsr(x) { if (x > 0) IRSR = x; }\nfunction decay(x) { DECAY = x; schedule(); }\nfunction damping(x) { DAMP = x; schedule(); }\nfunction load() { loaded = true; cache = null; cacheKey = \"\"; rebuild(); }\nfunction clear() {\n\tloaded = false;\n\toutlet(0, \"nparts\", -1);\n\toutlet(0, \"have_ir\", 0);\n\toutlet(1, \"set\", \"no IR loaded\");\n}\nfunction schedule() { if (loaded) { task.cancel(); rest.cancel(); task.schedule(250); } }\n\n// ---------------------------------------------------------------- helpers\nfunction fft(re, im, n, sgn) {\n\tvar i, j = 0, m, len, half, step, k, wr, wi, ang, vr, vi, ur, ui, t;\n\tfor (i = 0; i < n - 1; i++) {\n\t\tif (i < j) {\n\t\t\tt = re[i]; re[i] = re[j]; re[j] = t;\n\t\t\tt = im[i]; im[i] = im[j]; im[j] = t;\n\t\t}\n\t\tm = n >> 1;\n\t\twhile (m >= 1 && j >= m) { j -= m; m >>= 1; }\n\t\tj += m;\n\t}\n\tfor (len = 2; len <= n; len <<= 1) {\n\t\thalf = len >> 1;\n\t\tang = sgn * 2 * Math.PI / len;\n\t\tfor (k = 0; k < half; k++) {\n\t\t\twr = Math.cos(ang * k); wi = Math.sin(ang * k);\n\t\t\tfor (i = 0; i < n; i += len) {\n\t\t\t\tvr = re[i + k + half] * wr - im[i + k + half] * wi;\n\t\t\t\tvi = re[i + k + half] * wi + im[i + k + half] * wr;\n\t\t\t\tur = re[i + k]; ui = im[i + k];\n\t\t\t\tre[i + k] = ur + vr; im[i + k] = ui + vi;\n\t\t\t\tre[i + k + half] = ur - vr; im[i + k + half] = ui - vi;\n\t\t\t}\n\t\t}\n\t}\n}\n\nfunction zeros(n) { var a = new Array(n); for (var i = 0; i < n; i++) a[i] = 0; return a; }\n\nfunction gcd(a, b) { while (b) { var t = a % b; a = b; b = t; } return a; }\n\n// Lanczos-8 resampler. Between whole-number rates the fractional positions repeat with period\n// P = outSR / gcd, so the normalised weights are built once per phase (same values as computing\n// them per sample, without millions of Math.sin calls).\nfunction lanczosResample(x, ratio, inSR, outSR) {   // ratio = outSR / inSR\n\tvar a = 8, n = Math.floor(x.length * ratio), y = new Array(n);\n\tvar scale = Math.min(1, ratio);             // low-pass when downsampling\n\tvar P = (inSR && outSR && inSR === Math.floor(inSR) && outSR === Math.floor(outSR)) ?\n\t\toutSR / gcd(outSR, inSR) : 0;\n\tvar table = null, ph, i, k, c, t, d, L, s, w;\n\tif (P > 0 && P <= 4096) {\n\t\ttable = [];\n\t\tfor (ph = 0; ph < P; ph++) {\n\t\t\tt = ph / ratio; c = Math.floor(t);\n\t\t\tvar wts = new Array(2 * a), sum = 0;\n\t\t\tfor (k = c - a + 1; k <= c + a; k++) {\n\t\t\t\td = (t - k) * scale;\n\t\t\t\tif (d === 0) L = 1;\n\t\t\t\telse if (Math.abs(d) >= a) L = 0;\n\t\t\t\telse L = a * Math.sin(Math.PI * d) * Math.sin(Math.PI * d / a) / (Math.PI * Math.PI * d * d);\n\t\t\t\twts[k - (c - a + 1)] = L;\n\t\t\t}\n\t\t\ttable.push({ off: c, w: wts });\n\t\t}\n\t}\n\tfor (i = 0; i < n; i++) {\n\t\tt = i / ratio; c = Math.floor(t); s = 0; w = 0;\n\t\tif (table) {\n\t\t\tvar e = table[i % P], shift = c - e.off;   // same fractional phase, whole-sample shift\n\t\t\tfor (k = 0; k < 2 * a; k++) {\n\t\t\t\tvar idx = e.off + shift - a + 1 + k;\n\t\t\t\tif (idx < 0 || idx >= x.length) continue;\n\t\t\t\ts += x[idx] * e.w[k]; w += e.w[k];\n\t\t\t}\n\t\t} else {\n\t\t\tfor (k = c - a + 1; k <= c + a; k++) {\n\t\t\t\tif (k < 0 || k >= x.length) continue;\n\t\t\t\td = (t - k) * scale;\n\t\t\t\tif (d === 0) L = 1;\n\t\t\t\telse if (Math.abs(d) >= a) L = 0;\n\t\t\t\telse L = a * Math.sin(Math.PI * d) * Math.sin(Math.PI * d / a) / (Math.PI * Math.PI * d * d);\n\t\t\t\ts += x[k] * L; w += L;\n\t\t\t}\n\t\t}\n\t\ty[i] = w !== 0 ? s / w : 0;\n\t}\n\treturn y;\n}\n\nfunction rt60(x, sr) {                          // Schroeder T20, as estimate_rt60()\n\tvar n = x.length, e = new Array(n), acc = 0, i;\n\tfor (i = n - 1; i >= 0; i--) { acc += x[i] * x[i]; e[i] = acc; }\n\tif (acc <= 0) return 0;\n\tvar i5 = -1, i25 = -1;\n\tfor (i = 0; i < n; i++) {\n\t\tvar db = 10 * Math.log(e[i] / e[0] + 1e-30) / Math.LN10;\n\t\tif (i5 < 0 && db <= -5) i5 = i;\n\t\tif (i25 < 0 && db <= -25) { i25 = i; break; }\n\t}\n\tif (i5 < 0 || i25 <= i5) return n / sr;\n\tvar sx = 0, sy = 0, sxx = 0, sxy = 0, m = i25 - i5;\n\tfor (i = i5; i < i25; i++) {\n\t\tvar tt = i / sr, yy = 10 * Math.log(e[i] / e[0] + 1e-30) / Math.LN10;\n\t\tsx += tt; sy += yy; sxx += tt * tt; sxy += tt * yy;\n\t}\n\tvar slope = (m * sxy - sx * sy) / (m * sxx - sx * sx);\n\treturn slope < 0 ? -60 / slope : 1e9;\n}\n\nfunction fbOnePole(x, c) {                      // zero-phase one-pole low-pass\n\tvar n = x.length, y = new Array(n), s = 0, i;\n\tfor (i = 0; i < n; i++) { s += c * (x[i] - s); y[i] = s; }\n\ts = 0;\n\tfor (i = n - 1; i >= 0; i--) { s += c * (y[i] - s); y[i] = s; }\n\treturn y;\n}\n\n// ---------------------------------------------------------------- main\n// H buffer layout (read by ech_conv.genexpr), one SLOT per sample rate so an offline export at\n// another rate finds its IR at once (no rebuild mid-render):\n//   [0] version 2   [1] slot count\n//   [2 + 6s ..]     slot s: rate, base, B, K1, K2, 0\n//   slot data at base:\n//     [0, 128)                     head FIR taps h[0..128)\n//     [128, offT)                  mid: 64-sample partitions of h[128..4B), FFT 128\n//     [offT, offF)                 tail: B-sample partitions of h[4B..32B), FFT 2B   (K1 <= 28)\n//     [offF, offF + K2*(8B+1)*2)   far: 8B-sample partitions of h[32B..), FFT 16B\n//   B = 1024 above 50 kHz, else 512. Each stage starts where its own latency ends (zero latency).\nvar RATES = [44100, 48000, 88200, 96000];\nvar HDR = 2 + 6 * 5;\n\nfunction slotRates() {\n\tvar r = RATES.slice(0);\n\tif (r.indexOf(SR) < 0) r.push(SR);\n\tr.sort(function (a, b) { return (a === SR ? -1 : 0) - (b === SR ? -1 : 0); });   // host rate first\n\treturn r;\n}\n\nfunction slotLen(rate, frames) {                // samples of IR at this rate (mirrors prepare())\n\tvar raw = Math.min(frames, Math.ceil(MAX_S * IRSR) + 8);\n\tvar len = IRSR !== rate ? Math.floor(raw * rate / IRSR) : raw;\n\treturn Math.min(len, Math.floor(MAX_S * rate));\n}\n\nfunction layoutFor(rate, n) {\n\tvar B = rate > 50000 ? 1024 : 512, B2 = 8 * B, T0 = 4 * B, T1 = 4 * B2, F = 128, BM = 64;\n\tvar KM = (T0 - F) / BM, offT = F + KM * (BM + 1) * 2;\n\tvar K1 = Math.max(0, Math.min(Math.ceil((Math.min(n, T1) - T0) / B), (T1 - T0) / B));\n\tvar K2 = n > T1 ? Math.min(Math.ceil((n - T1) / B2), MAX_PARTS) : 0;\n\tvar offF = offT + K1 * (B + 1) * 2;\n\treturn { B: B, B2: B2, T0: T0, T1: T1, F: F, BM: BM, KM: KM, offT: offT, K1: K1, K2: K2, offF: offF,\n\t\tsize: offF + K2 * (B2 + 1) * 2 };\n}\n\nfunction prepare(ib, frames, chans, rate) {     // resample -> cap/fade -> decay/damping -> energy norm\n\tvar key = rate + \"/\" + IRSR + \"/\" + frames, c, i;\n\tif (!cache || cacheKey !== String(frames)) { cache = {}; cacheKey = String(frames); }\n\tif (!cache[key]) {\n\t\tvar res = [];\n\t\tfor (c = 0; c < chans; c++) {\n\t\t\tvar raw = ib.peek(c + 1, 0, frames);\n\t\t\tif (typeof raw === \"number\") raw = [raw];\n\t\t\tif (raw.length > MAX_S * IRSR + 8) raw = raw.slice(0, Math.ceil(MAX_S * IRSR) + 8);\n\t\t\tif (IRSR !== rate) raw = lanczosResample(raw, rate / IRSR, IRSR, rate);\n\t\t\tres.push(raw);\n\t\t}\n\t\tif (chans === 1) res.push(res[0]);\n\t\tcache[key] = res;\n\t}\n\tvar ch = [cache[key][0].slice(0), cache[key][1].slice(0)];\n\tvar n = Math.min(ch[0].length, Math.floor(MAX_S * rate));\n\tvar fade = Math.floor(0.05 * rate);\n\tfor (c = 0; c < 2; c++) {\n\t\tch[c].length = n;\n\t\tif (ch[0].length >= MAX_S * rate - 1)\n\t\t\tfor (i = 0; i < fade; i++) ch[c][n - 1 - i] *= i / fade;\n\t}\n\tvar mono = new Array(n);\n\tfor (i = 0; i < n; i++) mono[i] = 0.5 * (ch[0][i] + ch[1][i]);\n\tvar rtIr = rt60(mono, rate);\n\tvar extra = Math.max(0, 6.91 * (1 / DECAY - 1 / Math.max(rtIr, 1e-3)));\n\tvar hiExtra = extra + DAMP * 6.91 / 0.6;\n\tvar cs = 1 - Math.exp(-2 * Math.PI * 2000 / rate);\n\tvar energy = 0;\n\tfor (c = 0; c < 2; c++) {\n\t\tvar lo = fbOnePole(ch[c], cs);\n\t\tfor (i = 0; i < n; i++) {\n\t\t\tvar t = i / rate;\n\t\t\tvar v = lo[i] * Math.exp(-extra * t) + (ch[c][i] - lo[i]) * Math.exp(-hiExtra * t);\n\t\t\tch[c][i] = v;\n\t\t\tenergy += v * v;\n\t\t}\n\t}\n\tvar g = 1 / (Math.sqrt(energy / 2) + 1e-12);\n\tfor (c = 0; c < 2; c++) for (i = 0; i < n; i++) ch[c][i] *= g;\n\treturn { ch: ch, n: n, rt: rtIr };\n}\n\nfunction writeSlot(hb, base, L, P) {\n\tvar re, im, out, c, i, k, idx;\n\tfunction spectrum(c, start, len, nfft, at) {\n\t\tre = zeros(nfft); im = zeros(nfft);\n\t\tfor (i = 0; i < len; i++) {\n\t\t\tidx = start + i;\n\t\t\tre[i] = idx < P.n ? P.ch[c][idx] : 0;\n\t\t}\n\t\tfft(re, im, nfft, -1);\n\t\tout = new Array(nfft + 2);\n\t\tfor (i = 0; i <= nfft / 2; i++) { out[2 * i] = re[i]; out[2 * i + 1] = im[i]; }\n\t\thb.poke(c + 1, base + at, out);\n\t}\n\tfor (c = 0; c < 2; c++) {\n\t\tout = new Array(L.F);\n\t\tfor (i = 0; i < L.F; i++) out[i] = i < P.n ? P.ch[c][i] : 0;\n\t\thb.poke(c + 1, base, out);\n\t\tfor (k = 0; k < L.KM; k++) spectrum(c, L.F + k * L.BM, L.BM, 2 * L.BM, L.F + k * (L.BM + 1) * 2);\n\t\tfor (k = 0; k < L.K1; k++) spectrum(c, L.T0 + k * L.B, L.B, 2 * L.B, L.offT + k * (L.B + 1) * 2);\n\t\tfor (k = 0; k < L.K2; k++) spectrum(c, L.T1 + k * L.B2, L.B2, 2 * L.B2, L.offF + k * (L.B2 + 1) * 2);\n\t}\n}\n\nfunction rebuild() {\n\tif (!loaded) return;\n\tvar ib = new Buffer(irName);\n\tvar frames = ib.framecount(), chans = Math.min(ib.channelcount(), 2);\n\tif (frames < 2) { clear(); outlet(1, \"set\", \"IR empty\"); return; }\n\toutlet(0, \"nparts\", -1);                    // mute convolver while rewriting H\n\n\tvar rates = slotRates(), lay = [], base = HDR, s;\n\tfor (s = 0; s < rates.length; s++) {\n\t\tlay.push(layoutFor(rates[s], slotLen(rates[s], frames)));\n\t\tlay[s].base = base;\n\t\tbase += lay[s].size;\n\t}\n\tvar hb = new Buffer(hName);\n\thb.send(\"sizeinsamps\", base);\n\tvar hdr = zeros(HDR);\n\thdr[0] = 2; hdr[1] = rates.length;\n\tfor (s = 0; s < rates.length; s++) {\n\t\thdr[2 + 6 * s] = rates[s]; hdr[3 + 6 * s] = lay[s].base;\n\t\thdr[4 + 6 * s] = lay[s].B; hdr[5 + 6 * s] = lay[s].K1; hdr[6 + 6 * s] = lay[s].K2;\n\t}\n\thb.poke(1, 0, hdr); hb.poke(2, 0, hdr);\n\t// host rate first, then unmute; the other rates are written while it plays\n\tvar P = prepare(ib, frames, chans, rates[0]);\n\twriteSlot(hb, lay[0].base, lay[0], P);\n\toutlet(0, \"bsize\", lay[0].B);\n\toutlet(0, \"nparts\", lay[0].K1 + lay[0].K2);\n\toutlet(0, \"have_ir\", 1);\n\toutlet(1, \"set\", \"IR \" + chans + \"ch \" + IRSR + \"Hz  RT60 \" + P.rt.toFixed(2) + \"s  \" +\n\t\t(P.n / rates[0]).toFixed(2) + \"s\");\n\t// other rates a moment later, so turning Decay/Damping only rebuilds the rate being heard\n\tpending = { rates: rates, lay: lay, frames: frames, chans: chans, next: 1 };\n\trest.cancel(); rest.schedule(500);\n}\n\nfunction buildRest() {\n\tif (!pending || !loaded) return;\n\tvar ib = new Buffer(irName), hb = new Buffer(hName), p = pending, s;\n\tfor (s = p.next; s < p.rates.length; s++) writeSlot(hb, p.lay[s].base, p.lay[s], prepare(ib, p.frames, p.chans, p.rates[s]));\n\tpending = null;\n}\n",
     "varname": "ech_ir_loader"
    }
   },
   {
    "box": {
     "id": "obj-11",
     "maxclass": "v8.codebox",
     "numinlets": 1,
     "numoutlets": 4,
     "outlettype": [
      "",
      "",
      "",
      ""
     ],
     "patching_rect": [
      600,
      100,
      260,
      120
     ],
     "code": "// ECHOLIVITY - IR browser / path helper.\n// [js ech_ui.js]\n// inlet:  lib <index>      library IR chosen in the IR menu (last item = \"User IR\")\n//         user <path>      file dropped on the drop zone\n//         restore <path>   user path restored from the Live Set (pattr)\n// outlet 0: messages for buffer~ ---echIR   (\"replace <path>\")\n// outlet 1: messages for the IR menu        (\"set <index>\")\n// outlet 2: status text\n// outlet 3: user path to store (pattr)\n\nautowatch = 1;\ninlets = 1;\noutlets = 4;\n\n// keep in sync with ir/catalogue.json (generated by tools/build_device.py)\nvar LIB = [\"TP_FISHER_K10_derickgtwk_STEREO_96k\", \"TP_BF_BirdVerb_FenderDeluxe_ST_44k\", \"TP_BF_BirdVerb_Supro_ST_44k\", \"TP_BF_FenderDeluxe_MONO_44k\", \"TP_BF_Supro_MONO_44k\", \"TP_MT_70sStereoSpring_01\", \"TP_MT_SilverFace_Spring_01\", \"TP_MT_Spring_Webcor\", \"SYN_DarkTank2S_C\", \"SYN_K10Spec_2S\", \"SYN_LongTank2S_A\", \"SYN_ShortTank3S_B\", \"SYN_SplashTank1S_D\"];\nvar NAMES = [\"Fisher K-10\", \"Bird-Verb Deluxe\", \"Bird-Verb Supro\", \"Fender Deluxe\", \"Supro\", \"70s Stereo Spring\", \"Silver Face Spring\", \"Spring + Webcor\", \"Synthetic Dark Tank\", \"Synthetic K-10 Spec\", \"Synthetic Long Tank\", \"Synthetic Short Tank\", \"Synthetic Splash\"];      // menu labels, same order as LIB\nvar userPath = \"\";\n\nfunction root() {\n\tvar p = this.patcher.filepath || \"\";\n\tvar i = p.lastIndexOf(\"/\");\n\tp = p.substring(0, i);               // .../device\n\ti = p.lastIndexOf(\"/\");\n\treturn p.substring(0, i);            // project root\n}\n\n// A library file may be missing: the third-party IRs are not bundled (licences unconfirmed), and the\n// default menu entry is the Fisher K-10 capture. Found in Live 12.4.6 on 2026-12-04: a fresh install\n// printed \"buffer~ ...TP_FISHER_K10...wav: can't open\" twice and ran with no IR.\nvar FALLBACK = \"SYN_K10Spec_2S\";\n\nfunction exists(p) {\n\tvar f = new File(p, \"read\");\n\tvar ok = f.isopen;\n\tf.close();\n\treturn ok;\n}\n\nfunction lib(i) {\n\ti = Math.floor(i);\n\tif (i < LIB.length) {\n\t\tvar dir = root() + \"/ir/processed/\";\n\t\tvar path = dir + LIB[i] + \"__norm48k.wav\";\n\t\tif (!exists(path)) {\n\t\t\tvar j = LIB.indexOf(FALLBACK);\n\t\t\tpost(\"Fisher Spring: \" + NAMES[i] + \" IR is not installed (third-party IRs are not bundled; see ir/originals/third_party/README.md). Using \" + NAMES[j] + \".\\n\");\n\t\t\toutlet(0, \"replace\", dir + FALLBACK + \"__norm48k.wav\");\n\t\t\toutlet(2, \"set\", NAMES[i] + \" not installed: using \" + NAMES[j]);\n\t\t\treturn;\n\t\t}\n\t\t// name first, then load: buffer~ reads synchronously and the loader then reports\n\t\t// channels / sample rate / RT60 / length on the same status line (QA step 2)\n\t\toutlet(2, \"set\", NAMES[i] + (LIB[i].indexOf(\"SYN_\") === 0 ? \" (synthetic IR)\" : \" (third-party IR)\"));\n\t\toutlet(0, \"replace\", path);\n\t} else if (userPath !== \"\") {\n\t\toutlet(0, \"replace\", userPath);\n\t\toutlet(2, \"set\", \"User: \" + userPath.substring(userPath.lastIndexOf(\"/\") + 1));\n\t} else {\n\t\toutlet(2, \"set\", \"Drop a WAV on the IR zone\");\n\t}\n}\n\nfunction user(p) {\n\tuserPath = String(p);\n\toutlet(3, userPath);\n\toutlet(1, \"set\", LIB.length);\n\tlib(LIB.length);\n}\n\nfunction restore(p) {\n\tif (p && String(p) !== \"\" && String(p) !== \"0\") userPath = String(p);\n}\n\nfunction anything() {\n\t// live.drop sends a bare path symbol\n\tif (messagename && messagename.indexOf(\"/\") >= 0) user(messagename);\n}\n",
     "varname": "ech_ui"
    }
   },
   {
    "box": {
     "id": "obj-12",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 10,
     "outlettype": [
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
     ],
     "patching_rect": [
      760,
      190,
      90,
      22
     ],
     "text": "info~ ---echIR"
    }
   },
   {
    "box": {
     "id": "obj-13",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      600,
      190,
      40,
      22
     ],
     "text": "t b b"
    }
   },
   {
    "box": {
     "id": "obj-14",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      600,
      215,
      40,
      22
     ],
     "text": "load"
    }
   },
   {
    "box": {
     "id": "obj-15",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      760,
      215,
      80,
      22
     ],
     "text": "prepend irsr"
    }
   },
   {
    "box": {
     "id": "obj-16",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 4,
     "outlettype": [
      "",
      "",
      "",
      ""
     ],
     "patching_rect": [
      600,
      270,
      220,
      22
     ],
     "text": "route bsize nparts have_ir"
    }
   },
   {
    "box": {
     "id": "obj-17",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      600,
      340,
      80,
      22
     ],
     "text": "prepend bsize"
    }
   },
   {
    "box": {
     "id": "obj-18",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      690,
      340,
      90,
      22
     ],
     "text": "prepend nparts"
    }
   },
   {
    "box": {
     "id": "obj-19",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      890,
      340,
      90,
      22
     ],
     "text": "prepend have_ir"
    }
   },
   {
    "box": {
     "id": "obj-20",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "bang",
      "int",
      "int"
     ],
     "patching_rect": [
      900,
      40,
      100,
      22
     ],
     "text": "live.thisdevice"
    }
   },
   {
    "box": {
     "id": "obj-21",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      900,
      80,
      80,
      22
     ],
     "text": "H ---echH"
    }
   },
   {
    "box": {
     "id": "obj-22",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 4,
     "outlettype": [
      "int",
      "float",
      "int",
      "int"
     ],
     "patching_rect": [
      1000,
      80,
      70,
      22
     ],
     "text": "dspstate~"
    }
   },
   {
    "box": {
     "id": "obj-23",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      110,
      70,
      22
     ],
     "text": "prepend sr"
    }
   },
   {
    "box": {
     "id": "obj-24",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 3,
     "outlettype": [
      "",
      "",
      ""
     ],
     "patching_rect": [
      900,
      130,
      160,
      22
     ],
     "text": "pattr userpath"
    }
   },
   {
    "box": {
     "id": "obj-25",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      900,
      160,
      260,
      22
     ],
     "text": "pattrstorage echstore @savemode 0 @autorestore 0",
     "parameter_enable": 1,
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "echstore",
       "parameter_shortname": "echstore",
       "parameter_type": 3,
       "parameter_invisible": 1,
       "parameter_modmode": 0
      }
     }
    }
   },
   {
    "box": {
     "id": "obj-26",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      900,
      190,
      100,
      22
     ],
     "text": "prepend restore"
    }
   },
   {
    "box": {
     "id": "obj-27",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1000,
      250,
      80,
      22
     ],
     "text": "prepend user"
    }
   },
   {
    "box": {
     "id": "obj-28",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "",
      "",
      ""
     ],
     "patching_rect": [
      900,
      60,
      60,
      22
     ],
     "text": "t b b b"
    }
   },
   {
    "box": {
     "id": "obj-29",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1080,
      80,
      140,
      22
     ],
     "text": "names ---echIR ---echH"
    }
   },
   {
    "box": {
     "id": "obj-30",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      136,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      0,
      0,
      740,
      169
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.0941,
      0.102,
      0.1137,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.0941,
      0.102,
      0.1137,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.0941,
      0.102,
      0.1137,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-31",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      140,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      6,
      4,
      158,
      142
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "border": 1,
     "bordercolor": [
      0.2039,
      0.2196,
      0.2431,
      1.0
     ],
     "rounded": 6
    }
   },
   {
    "box": {
     "id": "obj-32",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      144,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      12,
      5,
      146,
      1.5
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-33",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      124,
      150,
      18
     ],
     "text": "CORE",
     "presentation": 1,
     "presentation_rect": [
      12,
      6,
      146,
      16
     ],
     "fontsize": 9,
     "fontname": "Arial Bold",
     "textcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-34",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      820,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      13,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Drive",
       "parameter_shortname": "Drive",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        25.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Drive",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-35",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      150,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-36",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      150,
      960,
      100,
      22
     ],
     "text": "prepend drive"
    }
   },
   {
    "box": {
     "id": "obj-37",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      1000,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      63,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Decay",
       "parameter_shortname": "Decay",
       "parameter_type": 0,
       "parameter_mmin": 0.3,
       "parameter_mmax": 8.0,
       "parameter_initial": [
        2.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 9,
       "parameter_units": "%.2f s",
       "parameter_exponent": 2.0,
       "parameter_modmode": 0
      }
     },
     "varname": "Decay",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-38",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      260,
      960,
      100,
      22
     ],
     "text": "prepend decay"
    }
   },
   {
    "box": {
     "id": "obj-39",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      260,
      990,
      100,
      22
     ],
     "text": "prepend decay"
    }
   },
   {
    "box": {
     "id": "obj-40",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      1180,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      113,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Tone",
       "parameter_shortname": "Tone",
       "parameter_type": 0,
       "parameter_mmin": -100.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        0.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Tone",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-41",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      370,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-42",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      370,
      960,
      100,
      22
     ],
     "text": "prepend tone"
    }
   },
   {
    "box": {
     "id": "obj-43",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      160,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      13,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Damping",
       "parameter_shortname": "Damping",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        80.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Damping",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-44",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-45",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      960,
      100,
      22
     ],
     "text": "prepend damping"
    }
   },
   {
    "box": {
     "id": "obj-46",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      480,
      990,
      100,
      22
     ],
     "text": "prepend damping"
    }
   },
   {
    "box": {
     "id": "obj-47",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      400,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      63,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Mix",
       "parameter_shortname": "Mix",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        35.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Mix",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-48",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      590,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-49",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      590,
      960,
      100,
      22
     ],
     "text": "prepend drywet"
    }
   },
   {
    "box": {
     "id": "obj-50",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      580,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      113,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Output",
       "parameter_shortname": "Output",
       "parameter_type": 0,
       "parameter_mmin": -24.0,
       "parameter_mmax": 6.0,
       "parameter_initial": [
        0.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 4,
       "parameter_modmode": 0
      }
     },
     "varname": "Output",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9412,
      0.6667,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-51",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      960,
      100,
      22
     ],
     "text": "prepend output"
    }
   },
   {
    "box": {
     "id": "obj-52",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      224,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      170,
      4,
      158,
      142
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "border": 1,
     "bordercolor": [
      0.2039,
      0.2196,
      0.2431,
      1.0
     ],
     "rounded": 6
    }
   },
   {
    "box": {
     "id": "obj-53",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      228,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      176,
      5,
      146,
      1.5
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-54",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      586,
      150,
      18
     ],
     "text": "SPRING",
     "presentation": 1,
     "presentation_rect": [
      176,
      6,
      146,
      16
     ],
     "fontsize": 9,
     "fontname": "Arial Bold",
     "textcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-55",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      880,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      177,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Boing",
       "parameter_shortname": "Boing",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        40.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Boing",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-56",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      810,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-57",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      810,
      960,
      100,
      22
     ],
     "text": "prepend boing"
    }
   },
   {
    "box": {
     "id": "obj-58",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      1060,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      227,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Tension",
       "parameter_shortname": "Tension",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        44.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Tension",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-59",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      920,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-60",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      920,
      960,
      100,
      22
     ],
     "text": "prepend tension"
    }
   },
   {
    "box": {
     "id": "obj-61",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      40,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      277,
      26,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Dispersion",
       "parameter_shortname": "Disperse",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        55.00000000000001
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Dispersion",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-62",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1030,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-63",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1030,
      960,
      100,
      22
     ],
     "text": "prepend dispersion"
    }
   },
   {
    "box": {
     "id": "obj-64",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      220,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      177,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Resonance",
       "parameter_shortname": "Reso",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        35.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Resonance",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-65",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1140,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-66",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1140,
      960,
      100,
      22
     ],
     "text": "prepend resonance"
    }
   },
   {
    "box": {
     "id": "obj-67",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      400,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      227,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Movement",
       "parameter_shortname": "Motion",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        30.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Movement",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.3529,
      0.6667,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-68",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1250,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-69",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1250,
      960,
      100,
      22
     ],
     "text": "prepend movement"
    }
   },
   {
    "box": {
     "id": "obj-70",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      296,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      334,
      4,
      158,
      142
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "border": 1,
     "bordercolor": [
      0.2039,
      0.2196,
      0.2431,
      1.0
     ],
     "rounded": 6
    }
   },
   {
    "box": {
     "id": "obj-71",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      300,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      340,
      5,
      146,
      1.5
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-72",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      382,
      150,
      18
     ],
     "text": "HYBRID",
     "presentation": 1,
     "presentation_rect": [
      340,
      6,
      146,
      16
     ],
     "fontsize": 9,
     "fontname": "Arial Bold",
     "textcolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-73",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      760,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      341,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "IR Level",
       "parameter_shortname": "IR",
       "parameter_type": 0,
       "parameter_mmin": -24.0,
       "parameter_mmax": 6.0,
       "parameter_initial": [
        0.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 4,
       "parameter_modmode": 0
      }
     },
     "varname": "IR Level",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-74",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1360,
      960,
      100,
      22
     ],
     "text": "prepend ir_level"
    }
   },
   {
    "box": {
     "id": "obj-75",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      880,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      391,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Model Level",
       "parameter_shortname": "Model",
       "parameter_type": 0,
       "parameter_mmin": -24.0,
       "parameter_mmax": 6.0,
       "parameter_initial": [
        0.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 4,
       "parameter_modmode": 0
      }
     },
     "varname": "Model Level",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-76",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1470,
      960,
      100,
      22
     ],
     "text": "prepend model_level"
    }
   },
   {
    "box": {
     "id": "obj-77",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      1000,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      441,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Hybrid Blend",
       "parameter_shortname": "Blend",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        50.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Hybrid Blend",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-78",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1580,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-79",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1580,
      960,
      100,
      22
     ],
     "text": "prepend blend"
    }
   },
   {
    "box": {
     "id": "obj-80",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      558,
      150,
      18
     ],
     "text": "ENGINE",
     "presentation": 1,
     "presentation_rect": [
      341,
      26,
      80,
      14
     ],
     "fontsize": 8,
     "fontname": "Arial",
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-81",
     "maxclass": "live.menu",
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "",
      "",
      "float"
     ],
     "patching_rect": [
      300,
      900,
      100,
      18
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      341,
      41,
      144,
      18
     ],
     "varname": "Engine Mode",
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Engine Mode",
       "parameter_shortname": "Engine",
       "parameter_type": 2,
       "parameter_enum": [
        "IR",
        "Model",
        "Parallel",
        "IR>Model",
        "Model>IR"
       ],
       "parameter_mmax": 4,
       "parameter_initial": [
        2
       ],
       "parameter_initial_enable": 1,
       "parameter_modmode": 0
      }
     },
     "bgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "activebgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "tricolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "bordercolor": [
      0.2353,
      0.251,
      0.2745,
      1.0
     ],
     "focusbordercolor": [
      0.5882,
      0.7843,
      0.4706,
      1.0
     ],
     "fontsize": 9.0
    }
   },
   {
    "box": {
     "id": "obj-82",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      300,
      930,
      120,
      22
     ],
     "text": "prepend engine_mode"
    }
   },
   {
    "box": {
     "id": "obj-83",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      348,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      498,
      4,
      158,
      142
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "border": 1,
     "bordercolor": [
      0.2039,
      0.2196,
      0.2431,
      1.0
     ],
     "rounded": 6
    }
   },
   {
    "box": {
     "id": "obj-84",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      352,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      504,
      5,
      146,
      1.5
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-85",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      68,
      150,
      18
     ],
     "text": "ADVANCED",
     "presentation": 1,
     "presentation_rect": [
      504,
      6,
      146,
      16
     ],
     "fontsize": 9,
     "fontname": "Arial Bold",
     "textcolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-86",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      340,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      505,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Pre-delay",
       "parameter_shortname": "Pre-Dly",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 250.0,
       "parameter_initial": [
        0.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 2,
       "parameter_exponent": 2.0,
       "parameter_modmode": 0
      }
     },
     "varname": "Pre-delay",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-87",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1800,
      960,
      100,
      22
     ],
     "text": "prepend predelay"
    }
   },
   {
    "box": {
     "id": "obj-88",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      460,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      555,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Width",
       "parameter_shortname": "Width",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 200.0,
       "parameter_initial": [
        100.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Width",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-89",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1910,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-90",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      1910,
      960,
      100,
      22
     ],
     "text": "prepend width"
    }
   },
   {
    "box": {
     "id": "obj-91",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      640,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      605,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Modulation",
       "parameter_shortname": "Mod",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        15.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Modulation",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-92",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      2020,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-93",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      2020,
      960,
      100,
      22
     ],
     "text": "prepend modulation"
    }
   },
   {
    "box": {
     "id": "obj-94",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      266,
      150,
      18
     ],
     "text": "IMPULSE RESPONSE",
     "presentation": 1,
     "presentation_rect": [
      505,
      22,
      144,
      14
     ],
     "fontsize": 8,
     "fontname": "Arial",
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-95",
     "maxclass": "live.menu",
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "",
      "",
      "float"
     ],
     "patching_rect": [
      500,
      900,
      140,
      18
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      505,
      36,
      144,
      18
     ],
     "varname": "IR",
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "IR",
       "parameter_shortname": "IR",
       "parameter_type": 2,
       "parameter_enum": [
        "Fisher K-10",
        "Bird-Verb Deluxe",
        "Bird-Verb Supro",
        "Fender Deluxe",
        "Supro",
        "70s Stereo Spring",
        "Silver Face Spring",
        "Spring + Webcor",
        "Synthetic Dark Tank",
        "Synthetic K-10 Spec",
        "Synthetic Long Tank",
        "Synthetic Short Tank",
        "Synthetic Splash",
        "User IR"
       ],
       "parameter_mmax": 13,
       "parameter_initial": [
        0
       ],
       "parameter_initial_enable": 1,
       "parameter_modmode": 0
      }
     },
     "bgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "activebgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "tricolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "bordercolor": [
      0.2353,
      0.251,
      0.2745,
      1.0
     ],
     "focusbordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ],
     "fontsize": 9.0
    }
   },
   {
    "box": {
     "id": "obj-96",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      500,
      930,
      80,
      22
     ],
     "text": "prepend lib"
    }
   },
   {
    "box": {
     "id": "obj-97",
     "maxclass": "live.drop",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      650,
      900,
      140,
      20
     ],
     "presentation": 1,
     "presentation_rect": [
      505,
      58,
      144,
      22
     ],
     "parameter_enable": 0,
     "legend": "Drop your own IR (WAV)",
     "fontsize": 8.0,
     "bgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "bordercolor": [
      0.2353,
      0.251,
      0.2745,
      1.0
     ],
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "focusbordercolor": [
      0.7451,
      0.5882,
      0.902,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-98",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      408,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      662,
      4,
      72,
      142
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.1294,
      0.1412,
      0.1569,
      1.0
     ],
     "border": 1,
     "bordercolor": [
      0.2039,
      0.2196,
      0.2431,
      1.0
     ],
     "rounded": 6
    }
   },
   {
    "box": {
     "id": "obj-99",
     "maxclass": "panel",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1500,
      412,
      60,
      40
     ],
     "presentation": 1,
     "presentation_rect": [
      668,
      5,
      60,
      1.5
     ],
     "background": 1,
     "ignoreclick": 1,
     "bgcolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "border": 0,
     "bordercolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "rounded": 0
    }
   },
   {
    "box": {
     "id": "obj-100",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      398,
      150,
      18
     ],
     "text": "KICK",
     "presentation": 1,
     "presentation_rect": [
      668,
      6,
      60,
      16
     ],
     "fontsize": 9,
     "fontname": "Arial Bold",
     "textcolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-101",
     "maxclass": "live.text",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      700,
      900,
      60,
      40
     ],
     "text": "KICK",
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      670,
      26,
      56,
      54
     ],
     "mode": 0,
     "texton": "KICK",
     "fontsize": 13.0,
     "fontname": "Arial Bold",
     "fontface": 1,
     "varname": "Kick",
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Kick",
       "parameter_shortname": "Kick",
       "parameter_type": 2,
       "parameter_enum": [
        "off",
        "on"
       ],
       "parameter_mmax": 1,
       "parameter_initial": [
        0
       ],
       "parameter_initial_enable": 1,
       "parameter_modmode": 0
      }
     },
     "bgcolor": [
      0.2353,
      0.1176,
      0.1098,
      1.0
     ],
     "bgoncolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "activebgcolor": [
      0.2353,
      0.1176,
      0.1098,
      1.0
     ],
     "activebgoncolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "bordercolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "textcolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "textoncolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "activetextcolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "activetextoncolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "focusbordercolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-102",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      700,
      950,
      40,
      22
     ],
     "text": "select 1"
    }
   },
   {
    "box": {
     "id": "obj-103",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "float"
     ],
     "patching_rect": [
      700,
      980,
      30,
      22
     ],
     "text": "f"
    }
   },
   {
    "box": {
     "id": "obj-104",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      "int"
     ],
     "patching_rect": [
      740,
      980,
      30,
      22
     ],
     "text": "+ 1"
    }
   },
   {
    "box": {
     "id": "obj-105",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      700,
      1010,
      90,
      22
     ],
     "text": "prepend kick"
    }
   },
   {
    "box": {
     "id": "obj-106",
     "maxclass": "live.dial",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      "float"
     ],
     "patching_rect": [
      340,
      900,
      44,
      48
     ],
     "parameter_enable": 1,
     "presentation": 1,
     "presentation_rect": [
      676,
      88,
      44,
      48
     ],
     "saved_attribute_attributes": {
      "valueof": {
       "parameter_longname": "Kick Strength",
       "parameter_shortname": "Strength",
       "parameter_type": 0,
       "parameter_mmin": 0.0,
       "parameter_mmax": 100.0,
       "parameter_initial": [
        70.0
       ],
       "parameter_initial_enable": 1,
       "parameter_unitstyle": 5,
       "parameter_modmode": 0
      }
     },
     "varname": "Kick Strength",
     "showname": 1,
     "shownumber": 1,
     "fontsize": 9.0,
     "activedialcolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ],
     "dialcolor": [
      0.2275,
      0.2431,
      0.2667,
      1.0
     ],
     "activeneedlecolor": [
      0.9216,
      0.9333,
      0.949,
      1.0
     ],
     "needlecolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "focusbordercolor": [
      0.9216,
      0.3333,
      0.2745,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-107",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      2240,
      930,
      50,
      22
     ],
     "text": "* 0.01"
    }
   },
   {
    "box": {
     "id": "obj-108",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      2240,
      960,
      100,
      22
     ],
     "text": "prepend kick_strength"
    }
   },
   {
    "box": {
     "id": "obj-109",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      596,
      150,
      18
     ],
     "text": "FISHER SPRING",
     "presentation": 1,
     "presentation_rect": [
      8,
      151,
      104,
      16
     ],
     "fontsize": 11,
     "fontname": "Arial Bold",
     "textcolor": [
      0.8745,
      0.8902,
      0.9098,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-110",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      618,
      150,
      18
     ],
     "text": "ECHOLIVITY",
     "presentation": 1,
     "presentation_rect": [
      116,
      153,
      66,
      14
     ],
     "fontsize": 8,
     "fontname": "Arial",
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-111",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      600,
      380,
      300,
      18
     ],
     "text": "no IR loaded",
     "presentation": 1,
     "presentation_rect": [
      190,
      153,
      308,
      14
     ],
     "fontsize": 8.0,
     "fontname": "Arial",
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-112",
     "maxclass": "comment",
     "numinlets": 1,
     "numoutlets": 0,
     "outlettype": [],
     "patching_rect": [
      1300,
      62,
      150,
      18
     ],
     "text": "PRESET",
     "presentation": 1,
     "presentation_rect": [
      504,
      153,
      44,
      14
     ],
     "fontsize": 8,
     "fontname": "Arial Bold",
     "textcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "fontface": 1
    }
   },
   {
    "box": {
     "id": "obj-113",
     "maxclass": "umenu",
     "numinlets": 1,
     "numoutlets": 3,
     "outlettype": [
      "int",
      "",
      ""
     ],
     "patching_rect": [
      40,
      1100,
      200,
      20
     ],
     "presentation": 1,
     "presentation_rect": [
      550,
      151,
      184,
      17
     ],
     "items": [
      "Load",
      "a",
      "preset...",
      ",",
      "01",
      "Fisher",
      "Reference",
      ",",
      "02",
      "Vintage",
      "Splash",
      ",",
      "03",
      "Deep",
      "Dub",
      "Spring",
      ",",
      "04",
      "Metallic",
      "Resonance",
      ",",
      "05",
      "Heavy",
      "Pressure",
      ",",
      "06",
      "Dark",
      "Chamber",
      ",",
      "07",
      "Long",
      "Dub",
      "Tail",
      ",",
      "08",
      "Broken",
      "Spring",
      ",",
      "09",
      "Short",
      "Percussion",
      "Spring",
      ",",
      "10",
      "Experimental",
      "Mechanical"
     ],
     "fontsize": 9.0,
     "arrow": 1,
     "bgcolor": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "bgfillcolor_type": "color",
     "bgfillcolor_color": [
      0.0706,
      0.0745,
      0.0863,
      1.0
     ],
     "textcolor": [
      0.7843,
      0.8039,
      0.8314,
      1.0
     ],
     "elementcolor": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ],
     "color": [
      0.5098,
      0.5333,
      0.5686,
      1.0
     ]
    }
   },
   {
    "box": {
     "id": "obj-114",
     "maxclass": "newobj",
     "numinlets": 2,
     "numoutlets": 11,
     "outlettype": [
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
     ],
     "patching_rect": [
      40,
      1130,
      300,
      22
     ],
     "text": "sel 1 2 3 4 5 6 7 8 9 10"
    }
   },
   {
    "box": {
     "id": "obj-115",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 21,
     "outlettype": [
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
     ],
     "patching_rect": [
      40,
      1220,
      900,
      22
     ],
     "text": "route drive decay tone damping mix output boing tension dispersion resonance movement ir_level model_level blend engine_mode predelay width modulation ir kick_strength"
    }
   },
   {
    "box": {
     "id": "obj-116",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      40,
      1160,
      200,
      22
     ],
     "text": "drive 15.0, decay 8.0, tone 0.0, damping 0.0, mix 100.0, output -2.0, boing 40.0, tension 44.0, dispersion 55.0, resonance 35.0, movement 30.0, ir_level 0.0, model_level 0.0, blend 50.0, engine_mode 0, predelay 0, width 100.0, modulation 15.0, ir 0"
    }
   },
   {
    "box": {
     "id": "obj-117",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      60,
      1162,
      200,
      22
     ],
     "text": "drive 35.0, decay 2.2, tone 35.0, damping 15.0, mix 40.0, output -3.0, boing 80.0, tension 55.0, dispersion 70.0, resonance 30.0, movement 25.0, ir_level 0.0, model_level 0.0, blend 45.0, engine_mode 2, predelay 0.0, width 100.0, modulation 15.0, ir 3"
    }
   },
   {
    "box": {
     "id": "obj-118",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      80,
      1164,
      200,
      22
     ],
     "text": "drive 30.0, decay 4.5, tone -25.0, damping 45.0, mix 100.0, output -6.0, boing 55.0, tension 35.0, dispersion 60.0, resonance 40.0, movement 30.0, ir_level 0.0, model_level 0.0, blend 40.0, engine_mode 2, predelay 12, width 100.0, modulation 15.0, ir 0"
    }
   },
   {
    "box": {
     "id": "obj-119",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      100,
      1166,
      200,
      22
     ],
     "text": "drive 20.0, decay 4.5, tone 20.0, damping 10.0, mix 40.0, output 0.0, boing 30.0, tension 70.0, dispersion 90.0, resonance 95.0, movement 15.0, ir_level 0.0, model_level 0.0, blend 50.0, engine_mode 1, predelay 0.0, width 100.0, modulation 10.0, ir 11"
    }
   },
   {
    "box": {
     "id": "obj-120",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      120,
      1168,
      200,
      22
     ],
     "text": "drive 85.0, decay 3.5, tone -10.0, damping 50.0, mix 45.0, output -4.0, boing 50.0, tension 40.0, dispersion 50.0, resonance 50.0, movement 35.0, ir_level 0.0, model_level 0.0, blend 60.0, engine_mode 4, predelay 0.0, width 100.0, modulation 15.0, ir 8"
    }
   },
   {
    "box": {
     "id": "obj-121",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      140,
      1170,
      200,
      22
     ],
     "text": "drive 10.0, decay 3.0, tone -55.0, damping 75.0, mix 35.0, output -4.0, boing 10.0, tension 25.0, dispersion 40.0, resonance 15.0, movement 10.0, ir_level 0.0, model_level 0.0, blend 30.0, engine_mode 2, predelay 25, width 130.0, modulation 25.0, ir 8"
    }
   },
   {
    "box": {
     "id": "obj-122",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      160,
      1172,
      200,
      22
     ],
     "text": "drive 30.0, decay 8.0, tone -10.0, damping 35.0, mix 100.0, output -6.0, boing 45.0, tension 45.0, dispersion 60.0, resonance 45.0, movement 30.0, ir_level 0.0, model_level 0.0, blend 50.0, engine_mode 2, predelay 0.0, width 100.0, modulation 15.0, ir 0"
    }
   },
   {
    "box": {
     "id": "obj-123",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      180,
      1174,
      200,
      22
     ],
     "text": "drive 55.0, decay 2.0, tone 10.0, damping 30.0, mix 50.0, output -5.0, boing 100.0, tension 30.0, dispersion 80.0, resonance 60.0, movement 100.0, ir_level 0.0, model_level 0.0, blend 75.0, engine_mode 3, predelay 0.0, width 100.0, modulation 40.0, ir 12"
    }
   },
   {
    "box": {
     "id": "obj-124",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      200,
      1176,
      200,
      22
     ],
     "text": "drive 15.0, decay 0.7, tone 30.0, damping 25.0, mix 30.0, output 0.0, boing 35.0, tension 85.0, dispersion 45.0, resonance 25.0, movement 15.0, ir_level 0.0, model_level 0.0, blend 35.0, engine_mode 2, predelay 0.0, width 140.0, modulation 15.0, ir 5"
    }
   },
   {
    "box": {
     "id": "obj-125",
     "maxclass": "message",
     "numinlets": 2,
     "numoutlets": 1,
     "outlettype": [
      ""
     ],
     "patching_rect": [
      220,
      1178,
      200,
      22
     ],
     "text": "drive 60.0, decay 7.0, tone 0.0, damping 20.0, mix 50.0, output -6.0, boing 70.0, tension 15.0, dispersion 100.0, resonance 80.0, movement 60.0, ir_level 0.0, model_level 0.0, blend 50.0, engine_mode 4, predelay 0.0, width 160.0, modulation 80.0, ir 8"
    }
   },
   {
    "box": {
     "id": "obj-126",
     "maxclass": "newobj",
     "numinlets": 1,
     "numoutlets": 2,
     "outlettype": [
      "",
      ""
     ],
     "patching_rect": [
      900,
      60,
      40,
      22
     ],
     "text": "t b b"
    }
   }
  ],
  "lines": [
   {
    "patchline": {
     "source": [
      "obj-1",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-1",
      1
     ],
     "destination": [
      "obj-2",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-1",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-1",
      1
     ],
     "destination": [
      "obj-4",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-2",
      0
     ],
     "destination": [
      "obj-4",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-2",
      1
     ],
     "destination": [
      "obj-3",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-3",
      0
     ],
     "destination": [
      "obj-4",
      3
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-3",
      1
     ],
     "destination": [
      "obj-4",
      4
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-4",
      0
     ],
     "destination": [
      "obj-5",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-4",
      1
     ],
     "destination": [
      "obj-5",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-4",
      2
     ],
     "destination": [
      "obj-6",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-6",
      0
     ],
     "destination": [
      "obj-7",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-7",
      0
     ],
     "destination": [
      "obj-2",
      2
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-11",
      0
     ],
     "destination": [
      "obj-8",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-8",
      1
     ],
     "destination": [
      "obj-13",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-13",
      1
     ],
     "destination": [
      "obj-12",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-13",
      0
     ],
     "destination": [
      "obj-14",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-12",
      0
     ],
     "destination": [
      "obj-15",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-15",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-14",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-10",
      0
     ],
     "destination": [
      "obj-16",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      0
     ],
     "destination": [
      "obj-17",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      1
     ],
     "destination": [
      "obj-18",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-16",
      2
     ],
     "destination": [
      "obj-19",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-17",
      0
     ],
     "destination": [
      "obj-3",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-18",
      0
     ],
     "destination": [
      "obj-3",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-19",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-20",
      0
     ],
     "destination": [
      "obj-28",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-28",
      2
     ],
     "destination": [
      "obj-29",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-29",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-28",
      1
     ],
     "destination": [
      "obj-21",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-21",
      0
     ],
     "destination": [
      "obj-3",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-28",
      1
     ],
     "destination": [
      "obj-22",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-22",
      1
     ],
     "destination": [
      "obj-23",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-23",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-11",
      3
     ],
     "destination": [
      "obj-24",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-24",
      0
     ],
     "destination": [
      "obj-26",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-26",
      0
     ],
     "destination": [
      "obj-11",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-34",
      0
     ],
     "destination": [
      "obj-35",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-35",
      0
     ],
     "destination": [
      "obj-36",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-36",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-36",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-37",
      0
     ],
     "destination": [
      "obj-38",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-38",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-37",
      0
     ],
     "destination": [
      "obj-39",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-39",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-40",
      0
     ],
     "destination": [
      "obj-41",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-41",
      0
     ],
     "destination": [
      "obj-42",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-42",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-43",
      0
     ],
     "destination": [
      "obj-44",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-44",
      0
     ],
     "destination": [
      "obj-45",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-45",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-44",
      0
     ],
     "destination": [
      "obj-46",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-46",
      0
     ],
     "destination": [
      "obj-10",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-47",
      0
     ],
     "destination": [
      "obj-48",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-48",
      0
     ],
     "destination": [
      "obj-49",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-49",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-50",
      0
     ],
     "destination": [
      "obj-51",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-51",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-55",
      0
     ],
     "destination": [
      "obj-56",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-56",
      0
     ],
     "destination": [
      "obj-57",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-57",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-58",
      0
     ],
     "destination": [
      "obj-59",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-59",
      0
     ],
     "destination": [
      "obj-60",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-60",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-61",
      0
     ],
     "destination": [
      "obj-62",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-62",
      0
     ],
     "destination": [
      "obj-63",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-63",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-64",
      0
     ],
     "destination": [
      "obj-65",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-65",
      0
     ],
     "destination": [
      "obj-66",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-66",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-67",
      0
     ],
     "destination": [
      "obj-68",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-68",
      0
     ],
     "destination": [
      "obj-69",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-69",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-73",
      0
     ],
     "destination": [
      "obj-74",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-74",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-75",
      0
     ],
     "destination": [
      "obj-76",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-76",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-77",
      0
     ],
     "destination": [
      "obj-78",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-78",
      0
     ],
     "destination": [
      "obj-79",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-79",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-81",
      0
     ],
     "destination": [
      "obj-82",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-82",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-82",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-86",
      0
     ],
     "destination": [
      "obj-87",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-87",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-88",
      0
     ],
     "destination": [
      "obj-89",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-89",
      0
     ],
     "destination": [
      "obj-90",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-90",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-91",
      0
     ],
     "destination": [
      "obj-92",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-92",
      0
     ],
     "destination": [
      "obj-93",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-93",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-95",
      0
     ],
     "destination": [
      "obj-96",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-96",
      0
     ],
     "destination": [
      "obj-11",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-11",
      1
     ],
     "destination": [
      "obj-95",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-97",
      0
     ],
     "destination": [
      "obj-27",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-27",
      0
     ],
     "destination": [
      "obj-11",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-101",
      0
     ],
     "destination": [
      "obj-102",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-102",
      0
     ],
     "destination": [
      "obj-103",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-103",
      0
     ],
     "destination": [
      "obj-104",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-104",
      0
     ],
     "destination": [
      "obj-103",
      1
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-103",
      0
     ],
     "destination": [
      "obj-105",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-105",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-105",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-106",
      0
     ],
     "destination": [
      "obj-107",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-107",
      0
     ],
     "destination": [
      "obj-108",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-108",
      0
     ],
     "destination": [
      "obj-2",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-108",
      0
     ],
     "destination": [
      "obj-4",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-10",
      1
     ],
     "destination": [
      "obj-111",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-11",
      2
     ],
     "destination": [
      "obj-111",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-113",
      0
     ],
     "destination": [
      "obj-114",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      0
     ],
     "destination": [
      "obj-34",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      1
     ],
     "destination": [
      "obj-37",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      2
     ],
     "destination": [
      "obj-40",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      3
     ],
     "destination": [
      "obj-43",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      4
     ],
     "destination": [
      "obj-47",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      5
     ],
     "destination": [
      "obj-50",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      6
     ],
     "destination": [
      "obj-55",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      7
     ],
     "destination": [
      "obj-58",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      8
     ],
     "destination": [
      "obj-61",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      9
     ],
     "destination": [
      "obj-64",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      10
     ],
     "destination": [
      "obj-67",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      11
     ],
     "destination": [
      "obj-73",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      12
     ],
     "destination": [
      "obj-75",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      13
     ],
     "destination": [
      "obj-77",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      14
     ],
     "destination": [
      "obj-81",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      15
     ],
     "destination": [
      "obj-86",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      16
     ],
     "destination": [
      "obj-88",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      17
     ],
     "destination": [
      "obj-91",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      18
     ],
     "destination": [
      "obj-95",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-115",
      19
     ],
     "destination": [
      "obj-106",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      0
     ],
     "destination": [
      "obj-116",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-116",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      1
     ],
     "destination": [
      "obj-117",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-117",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      2
     ],
     "destination": [
      "obj-118",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-118",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      3
     ],
     "destination": [
      "obj-119",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-119",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      4
     ],
     "destination": [
      "obj-120",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-120",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      5
     ],
     "destination": [
      "obj-121",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-121",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      6
     ],
     "destination": [
      "obj-122",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-122",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      7
     ],
     "destination": [
      "obj-123",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-123",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      8
     ],
     "destination": [
      "obj-124",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-124",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-114",
      9
     ],
     "destination": [
      "obj-125",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-125",
      0
     ],
     "destination": [
      "obj-115",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-28",
      0
     ],
     "destination": [
      "obj-126",
      0
     ]
    }
   },
   {
    "patchline": {
     "source": [
      "obj-126",
      0
     ],
     "destination": [
      "obj-95",
      0
     ]
    }
   }
  ],
  "description": "Echolivity - Fisher Spring Hybrid. Convolution + physical spring model. Zero latency for live use: IR, Model and Parallel add no delay. The IR modes cost more CPU in return (about 16% per instance at 44.1 kHz / 64 samples); Model mode is about 1-2%, and the convolver switches off when the input is silent.",
  "digest": "Hybrid spring reverb",
  "tags": "reverb spring dub",
  "dependency_cache": [],
  "latency": 0,
  "is_mpe": 0,
  "minimum_live_version": "12.0",
  "minimum_max_version": "8.6",
  "bglocked": 0,
  "default_fontface": 0,
  "gridonopen": 1,
  "gridsnaponopen": 1,
  "objectsnaponopen": 1,
  "statusbarvisible": 2,
  "toolbarvisible": 1,
  "lefttoolbarpinned": 0,
  "toptoolbarpinned": 0,
  "righttoolbarpinned": 0,
  "bottomtoolbarpinned": 0,
  "toolbars_unpinned_last_save": 0,
  "tallnewobj": 0,
  "boxanimatetime": 200,
  "enablehscroll": 1,
  "enablevscroll": 1,
  "subpatcher_template": "",
  "style": "",
  "autosave": 0,
  "assistshowspatchername": 0,
  "external_mpe_tuning_enabled": 0,
  "platform_compatibility": 0,
  "openrectmode": 0,
  "project": {
   "version": 1,
   "creationdate": 1763424000,
   "modificationdate": 1763424000,
   "viewrect": [
    0.0,
    0.0,
    300.0,
    500.0
   ],
   "autoorganize": 1,
   "hideprojectwindow": 1,
   "showdependencies": 1,
   "autolocalize": 0,
   "contents": {
    "patchers": {}
   },
   "layout": {},
   "searchpath": {},
   "detailsvisible": 0,
   "amxdtype": 1633771873,
   "readonly": 0,
   "devpathtype": 0,
   "devpath": ".",
   "sortmode": 0,
   "viewmode": 0,
   "includepackages": 0
  },
  "parameters": {
   "obj-25": [
    "echstore",
    "echstore",
    0
   ],
   "obj-34": [
    "Drive",
    "Drive",
    0
   ],
   "obj-37": [
    "Decay",
    "Decay",
    0
   ],
   "obj-40": [
    "Tone",
    "Tone",
    0
   ],
   "obj-43": [
    "Damping",
    "Damping",
    0
   ],
   "obj-47": [
    "Mix",
    "Mix",
    0
   ],
   "obj-50": [
    "Output",
    "Output",
    0
   ],
   "obj-55": [
    "Boing",
    "Boing",
    0
   ],
   "obj-58": [
    "Tension",
    "Tension",
    0
   ],
   "obj-61": [
    "Dispersion",
    "Disperse",
    0
   ],
   "obj-64": [
    "Resonance",
    "Reso",
    0
   ],
   "obj-67": [
    "Movement",
    "Motion",
    0
   ],
   "obj-73": [
    "IR Level",
    "IR",
    0
   ],
   "obj-75": [
    "Model Level",
    "Model",
    0
   ],
   "obj-77": [
    "Hybrid Blend",
    "Blend",
    0
   ],
   "obj-81": [
    "Engine Mode",
    "Engine",
    0
   ],
   "obj-86": [
    "Pre-delay",
    "Pre-Dly",
    0
   ],
   "obj-88": [
    "Width",
    "Width",
    0
   ],
   "obj-91": [
    "Modulation",
    "Mod",
    0
   ],
   "obj-95": [
    "IR",
    "IR",
    0
   ],
   "obj-101": [
    "Kick",
    "Kick",
    0
   ],
   "obj-106": [
    "Kick Strength",
    "Strength",
    0
   ],
   "parameterbanks": {
    "0": {
     "index": 0,
     "name": "Core",
     "parameters": [
      "Drive",
      "Decay",
      "Tone",
      "Damping",
      "Mix",
      "Output",
      "-",
      "-"
     ]
    },
    "1": {
     "index": 1,
     "name": "Spring",
     "parameters": [
      "Boing",
      "Tension",
      "Dispersion",
      "Resonance",
      "Movement",
      "-",
      "-",
      "-"
     ]
    },
    "2": {
     "index": 2,
     "name": "Hybrid",
     "parameters": [
      "Engine Mode",
      "IR",
      "IR Level",
      "Model Level",
      "Hybrid Blend",
      "-",
      "-",
      "-"
     ]
    },
    "3": {
     "index": 3,
     "name": "Advanced",
     "parameters": [
      "Pre-delay",
      "Width",
      "Modulation",
      "-",
      "-",
      "-",
      "-",
      "-"
     ]
    },
    "4": {
     "index": 4,
     "name": "More",
     "parameters": [
      "Kick",
      "Kick Strength",
      "-",
      "-",
      "-",
      "-",
      "-",
      "-"
     ]
    }
   },
   "inherited_shortname": 1
  }
 }
}