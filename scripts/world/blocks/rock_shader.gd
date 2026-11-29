class_name RockShader
extends RefCounted
## Roche des blocs : part du shader de surface (ArtShaders.SURFACE) propre aux blocs, insérée à ses repères
## « // @rock_… » (ArtStyle._variant). Tout y est pris au centre d'un pixel (ArtStyle.ROCK_PIXELS par côté de bloc),
## taches et stries comprises : la roche est faite de carrés, comme le reste de la DA. Au bord de chaque face, la roche
## d'un voisin collé déborde en colonnes de pixels, sa texture et son éclat prolongés, ou la nôtre chez lui (RockFringes).

const UNIFORMS := """uniform float half_cell = 0.5;  // demi-côté d'un bloc (m)
uniform float pixels = 16.0;  // pixels par côté d'un bloc
instance uniform float tone = 1.0;  // éclat de la roche (facteur linéaire de la teinte), selon la rareté de son minerai
instance uniform float ident = -1.0;  // numéro de sa texture (Blocks.model ; -1 : décalée de seed)
// Voisins par une face (+x, +y, +z ; -x, -y, -z) et par une arête (paires d'axes xy, xz, yz ; signes ++, +-, -+, --) :
// numéro de sa texture + 0,5 + 0,4 × (son éclat moins le nôtre) (bleed, fold), avancée de sa frange de 0 à 1 (reach,
// touch : pour un voisin par une arête, c'est aussi sa présence, qui efface dans ce coin rentrant la frange du voisin
// par une face, à moitié cachée).
instance uniform vec3 bleed_pos;
instance uniform vec3 bleed_neg;
instance uniform vec3 reach_pos;
instance uniform vec3 reach_neg;
instance uniform vec4 fold_xy;
instance uniform vec4 fold_xz;
instance uniform vec4 fold_yz;
instance uniform vec4 touch_xy;
instance uniform vec4 touch_xz;
instance uniform vec4 touch_yz;
instance uniform vec3 anchor;  // place du bloc dans la grille : repère commun aux franges de deux voisins
instance uniform vec3 seed;  // décalage de la texture d'un bloc sans numéro
varying vec3 lp;"""

const FUNCTIONS := """const float SPILL = 6.0;  // plus long débordement (pixels)

// Centre du pixel sous le point p de la face de normale n (repère du bloc) : cube de pixels calé sur les arêtes du
// bloc, pris juste sous la face, sans quoi elle tomberait entre deux couches.
vec3 pixel(vec3 p, vec3 n) {
	float px = 2.0 * half_cell / pixels;
	return (floor((p - n * 0.5 * px + half_cell) / px) + 0.5) * px - half_cell;
}

// Relief (m) d'un joint au point x, de moyenne nulle : trois octaves, de plus fines tomberaient sous le pixel.
float front(vec3 x) {
	return 0.5 * noise(x) + 0.25 * noise(x * 2.03) + 0.125 * noise(x * 4.12) - 0.4375;
}

// Débordement signé (pixels, de 1 à SPILL) de la colonne de pixels au point e d'un joint, le même des deux côtés : le
// relief, plus un écart propre à la colonne. Jamais nul ni régulier : tout joint déborde, aucun ne reste droit.
float spill(vec3 e, float salt) {
	float d = front(e * 3.0 + salt * 19.0) * pixels / (2.0 * half_cell) + 2.0 * hash(e * 5.3 + salt) - 1.0;
	return sign(d) * clamp(abs(d), 1.0, SPILL);
}

// Décalage de la texture d'un bloc d'après son numéro : ses voisins la retrouvent pour la prolonger chez eux.
vec3 grain_of(float id) {
	return fract(id * vec3(0.1031, 0.1137, 0.1379) + vec3(0.17, 0.43, 0.71)) * 50.0;
}"""

const VERTEX := "lp = VERTEX;"

const PIXEL := """vec3 q = pixel(lp, nrm);
	// À qui est ce pixel : à ce bloc, ou à un voisin qui déborde ici (sa place off, son éclat rock, sa texture tex).
	// Depuis chacune des quatre arêtes de la face (axe j), en colonnes de pixels (spill). Voisin par une face si sa
	// face continue celle-ci ; par l'arête dans un coin rentrant, la frange s'y plie. Joint lu dans le repère de la
	// grille (anchor), sur son plan ou sa ligne : les deux blocs y trouvent la même colonne, de signe opposé, et elle ne
	// déborde que d'un côté. Plusieurs franges : la plus profonde l'emporte.
	int j = an.x > an.y ? (an.x > an.z ? 0 : 2) : (an.y > an.z ? 1 : 2);
	float sj = sign(nrm[j]);
	float px = 2.0 * half_cell / pixels;
	vec3 at = anchor;
	vec3 g = at + q;
	vec3 bp = bleed_pos;
	vec3 bn = bleed_neg;
	vec3 rp = reach_pos;
	vec3 rn = reach_neg;
	vec3 off = vec3(0.0);
	float rock = tone;
	float tex = ident;
	float deep = 0.0;
	for (int o = 0; o < 2; o++) {
		int k = (j + 1 + o) % 3;  // axe qui traverse l'arête
		int ab = min(j, k) + max(j, k);  // paire d'axes de l'arête : 1 xy, 2 xz, 3 yz
		vec4 fold = ab == 1 ? fold_xy : (ab == 2 ? fold_xz : fold_yz);
		vec4 touch = ab == 1 ? touch_xy : (ab == 2 ? touch_xz : touch_yz);
		for (int t = 0; t < 2; t++) {
			float sk = t == 0 ? 1.0 : -1.0;
			float dist = max(half_cell - sk * q[k], 0.0);  // de l'arête au centre du pixel (m)
			if (dist > SPILL * px) {
				continue;
			}
			float sa = j < k ? sj : sk;  // signes du voisin par l'arête, axe le plus petit d'abord
			float sb = j < k ? sk : sj;
			int r = (sa < 0.0 ? 2 : 0) + (sb < 0.0 ? 1 : 0);
			float held = touch[r];
			vec3 side = vec3(0.0);
			side[k] = sk * 2.0 * half_cell;  // place du voisin par une face
			if (held > 0.0) {
				vec3 e = g;
				e[j] = at[j] + sj * half_cell;
				e[k] = at[k] + sk * half_cell;
				float d = sa * spill(e, float(6 - j - k)) * held * px - dist;
				if (d > deep) {
					deep = d;
					off = side;
					off[j] = sj * 2.0 * half_cell;
					rock = tone + (fract(fold[r]) - 0.5) / 0.4;
					tex = floor(fold[r]);
				}
			}
			float reach = min(sk > 0.0 ? rp[k] : rn[k], 1.0 - held);
			if (reach > 0.0) {
				vec3 e = g;
				e[k] = at[k] + sk * half_cell;
				float d = sk * spill(e, float(k)) * reach * px - dist;
				if (d > deep) {
					deep = d;
					off = side;
					float v = sk > 0.0 ? bp[k] : bn[k];
					rock = tone + (fract(v) - 0.5) / 0.4;
					tex = floor(v);
				}
			}
		}
	}
	sp = q - off + (tex >= 0.0 ? grain_of(tex) : seed);"""

const FRINGES := "c *= rock;"

const PARTS := {"uniforms": UNIFORMS, "functions": FUNCTIONS, "vertex": VERTEX, "pixel": PIXEL, "fringes": FRINGES}


## Code du shader de surface, la roche des blocs insérée à ses repères.
static func inject(code: String) -> String:
	for mark: String in PARTS:
		assert(code.contains("// @rock_" + mark), mark)
		code = code.replace("// @rock_" + mark, PARTS[mark])
	return code
