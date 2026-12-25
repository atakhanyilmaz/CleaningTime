/**
 * CleaningTime — Offline Interactive Anime Maid Companion Stage
 *
 * Modeled directly after the CleaningTime app icon:
 *   - Purple-haired anime maid with white scalloped headdress, sapphire eyes,
 *     signature cheerful wink, rosy blush, dark maid uniform, white apron,
 *     coral-pink collar bow, and stitched mint microfiber cleaning cloth.
 *   - Live2D-style rigged multi-layer SVG with 60fps cursor eye-tracking,
 *     2.5D head/hair parallax, spring squash-and-stretch, natural blinking/winking,
 *     active figure-8 cloth wiping, and joyful celebration expressions.
 *   - Dual HiDPI Canvas2D layers for pastel bokeh, twinkling 4-point anime sparkles,
 *     magical lavender-mint cleaning shield ripples, wipe trails, and heart/star bursts.
 */
(function (global) {
  "use strict";

  const VALID_STATES = new Set(["idle", "cleaning", "celebrating"]);
  const VALID_THEMES = new Set(["dark", "light"]);

  const THEME_CONFIG = Object.freeze({
    dark: {
      auraCore: "rgba(155, 130, 243, 0.28)",
      auraMid: "rgba(142, 216, 255, 0.14)",
      auraOuter: "rgba(244, 107, 156, 0.0)",
      bokehColors: [
        "rgba(186, 230, 255, 0.18)",
        "rgba(196, 181, 253, 0.20)",
        "rgba(249, 168, 212, 0.16)",
        "rgba(110, 231, 223, 0.16)",
      ],
      ambientStarColors: ["#FFFFFF", "#E0F2FE", "#DDD6FE", "#FBCFE8"],
      shieldPrimary: "#67E8DF",
      shieldSecondary: "#A78BFA",
      shieldAlpha: 0.56,
    },
    light: {
      auraCore: "rgba(255, 255, 255, 0.72)",
      auraMid: "rgba(210, 244, 255, 0.34)",
      auraOuter: "rgba(179, 176, 255, 0.0)",
      bokehColors: [
        "rgba(255, 255, 255, 0.44)",
        "rgba(224, 242, 255, 0.42)",
        "rgba(255, 220, 238, 0.34)",
        "rgba(195, 250, 245, 0.34)",
      ],
      ambientStarColors: ["#FFFFFF", "#FFFFFF", "#F5F3FF", "#FFF1F5"],
      shieldPrimary: "#2EC9BC",
      shieldSecondary: "#7C5CE6",
      shieldAlpha: 0.44,
    },
  });

  const BURST_PALETTES = Object.freeze({
    idle: ["#FFFFFF", "#DDD6FE", "#F9A8D4", "#99F6E4"],
    cleaning: ["#FFFFFF", "#67E8DF", "#93C5FD", "#C4B5FD"],
    celebrating: ["#FDE047", "#FFFFFF", "#FF78A8", "#67E8DF", "#C4B5FD"],
    tap: ["#FF70A0", "#FFFFFF", "#FBCFE8", "#C4B5FD"],
  });

  /**
   * Builds the rigged, multi-layer Anime Maid SVG matching docs/assets/app-icon.png.
   * ViewBox 400x220 frames her head, eyes, coral-pink bow, and mint cloth cleanly
   * above the dashboard speech bubble.
   */
  function buildMaidSVGMarkup() {
    return `
      <svg id="maid-svg" viewBox="0 -8 400 228" preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg">
        <defs>
          <!-- Purple anime hair gradients -->
          <linearGradient id="hair-main-grad" x1="0.2" y1="0" x2="0.8" y2="1">
            <stop offset="0%" stop-color="#8769DA" />
            <stop offset="48%" stop-color="#6F51C3" />
            <stop offset="100%" stop-color="#583BA8" />
          </linearGradient>

          <linearGradient id="hair-back-grad" x1="0.5" y1="0" x2="0.5" y2="1">
            <stop offset="0%" stop-color="#6C4EC0" />
            <stop offset="60%" stop-color="#5A3EA9" />
            <stop offset="100%" stop-color="#4A3091" />
          </linearGradient>

          <linearGradient id="hair-highlight-grad" x1="0" y1="0" x2="1" y2="0.3">
            <stop offset="0%" stop-color="#C6B5FF" stop-opacity="0.15" />
            <stop offset="50%" stop-color="#D8CCFF" stop-opacity="0.72" />
            <stop offset="100%" stop-color="#C6B5FF" stop-opacity="0.12" />
          </linearGradient>

          <!-- Warm porcelain anime skin -->
          <linearGradient id="skin-grad" x1="0.5" y1="0" x2="0.5" y2="1">
            <stop offset="0%" stop-color="#FFF0E5" />
            <stop offset="68%" stop-color="#FFE5D4" />
            <stop offset="100%" stop-color="#FBD8C3" />
          </linearGradient>

          <!-- Sapphire blue anime eye iris -->
          <linearGradient id="iris-grad" x1="0.5" y1="0" x2="0.5" y2="1">
            <stop offset="0%" stop-color="#123C94" />
            <stop offset="42%" stop-color="#1E6FE0" />
            <stop offset="78%" stop-color="#3BB0FF" />
            <stop offset="100%" stop-color="#7EE4FF" />
          </linearGradient>

          <!-- White frilly maid headdress & apron shading -->
          <linearGradient id="white-cloth-grad" x1="0.5" y1="0" x2="0.5" y2="1">
            <stop offset="0%" stop-color="#FFFFFF" />
            <stop offset="82%" stop-color="#F6F4FF" />
            <stop offset="100%" stop-color="#E6E0F8" />
          </linearGradient>

          <!-- Dark navy-plum maid dress -->
          <linearGradient id="dress-grad" x1="0.5" y1="0" x2="0.5" y2="1">
            <stop offset="0%" stop-color="#362F50" />
            <stop offset="100%" stop-color="#231D38" />
          </linearGradient>

          <!-- Iconic coral-pink maid ribbon bow -->
          <linearGradient id="bow-grad" x1="0.3" y1="0" x2="0.7" y2="1">
            <stop offset="0%" stop-color="#FF84AC" />
            <stop offset="55%" stop-color="#F86292" />
            <stop offset="100%" stop-color="#DC4476" />
          </linearGradient>

          <!-- Mint-aqua microfiber cleaning cloth -->
          <linearGradient id="cloth-grad" x1="0.15" y1="0" x2="0.85" y2="1">
            <stop offset="0%" stop-color="#BFFCF5" />
            <stop offset="55%" stop-color="#87EFE6" />
            <stop offset="100%" stop-color="#5FD9CE" />
          </linearGradient>

          <linearGradient id="cloth-fold-grad" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0%" stop-color="#60CFC6" />
            <stop offset="100%" stop-color="#43B5AC" />
          </linearGradient>

          <!-- Soft rosy cheek blush -->
          <radialGradient id="blush-grad" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stop-color="#FF86A6" stop-opacity="0.78" />
            <stop offset="65%" stop-color="#FF9BB5" stop-opacity="0.48" />
            <stop offset="100%" stop-color="#FF9BB5" stop-opacity="0" />
          </radialGradient>

          <!-- Clip paths for crisp iris movement inside sclera -->
          <clipPath id="left-eye-clip">
            <ellipse cx="177" cy="98" rx="13.5" ry="15" />
          </clipPath>
          <clipPath id="right-eye-clip">
            <ellipse cx="223" cy="98" rx="13.5" ry="15" />
          </clipPath>
        </defs>

        <!-- ROOT CHARACTER RIG -->
        <g id="rig-root" transform="translate(0, 0)">

          <!-- BACK HAIR (flowing purple silhouette flaring softly outward) -->
          <g id="rig-back-hair">
            <path
              d="M 142 52
                 C 132 95, 127 154, 111 214
                 C 129 224, 152 228, 174 226
                 L 226 226
                 C 248 228, 271 224, 289 214
                 C 273 154, 268 95, 258 52
                 C 246 30, 224 24, 200 24
                 C 176 24, 154 30, 142 52 Z"
              fill="url(#hair-back-grad)"
              stroke="#3A2B56"
              stroke-width="3.6"
              stroke-linejoin="round"
            />
            <!-- Deep inner hair shadow framing neck & shoulders -->
            <path
              d="M 150 96 C 146 140, 142 180, 132 224 L 268 224 C 258 180, 254 140, 250 96 Z"
              fill="#3F277D"
              opacity="0.52"
            />
          </g>

          <!-- TORSO: DARK MAID DRESS + WHITE APRON + CORAL-PINK BOW -->
          <g id="rig-torso">
            <!-- Neck -->
            <path
              d="M 190 128 L 190 148 C 190 153, 210 153, 210 148 L 210 128 Z"
              fill="url(#skin-grad)"
              stroke="#3A2B56"
              stroke-width="3.2"
            />
            <!-- Soft chin shadow on neck -->
            <path d="M 191 132 Q 200 141 209 132 L 209 138 Q 200 144 191 138 Z" fill="#EBBDA7" opacity="0.7" />

            <!-- Dark navy-plum maid dress shoulders & torso -->
            <path
              d="M 145 228
                 C 145 180, 155 153, 178 147
                 L 222 147
                 C 245 153, 255 180, 255 228 Z"
              fill="url(#dress-grad)"
              stroke="#3A2B56"
              stroke-width="3.6"
              stroke-linejoin="round"
            />

            <!-- Subtle dress shoulder highlights -->
            <path
              d="M 156 172 C 160 160, 168 154, 177 152"
              fill="none"
              stroke="#524873"
              stroke-width="2.5"
              stroke-linecap="round"
              opacity="0.7"
            />
            <path
              d="M 244 172 C 240 160, 232 154, 223 152"
              fill="none"
              stroke="#524873"
              stroke-width="2.5"
              stroke-linecap="round"
              opacity="0.7"
            />

            <!-- White frilly maid shoulder straps / apron bib -->
            <path
              d="M 173 148
                 L 227 148
                 L 234 228
                 L 166 228 Z"
              fill="url(#white-cloth-grad)"
              stroke="#3A2B56"
              stroke-width="3.2"
              stroke-linejoin="round"
            />
            <!-- Subtle apron vertical seam accents -->
            <path d="M 179 156 L 174 224" stroke="#DDD6F3" stroke-width="1.8" stroke-linecap="round" />
            <path d="M 221 156 L 226 224" stroke="#DDD6F3" stroke-width="1.8" stroke-linecap="round" />

            <!-- White collar petals behind bow -->
            <path
              d="M 178 147 Q 189 157 200 152 Q 211 157 222 147 Q 211 142 200 146 Q 189 142 178 147 Z"
              fill="#FFFFFF"
              stroke="#3A2B56"
              stroke-width="2.6"
              stroke-linejoin="round"
            />

            <!-- ICONIC CORAL-PINK COLLAR BOW -->
            <g id="rig-bow">
              <!-- Bow tails -->
              <path
                d="M 196 157 L 183 176 L 193 172 L 199 162 Z"
                fill="url(#bow-grad)"
                stroke="#3A2B56"
                stroke-width="2.8"
                stroke-linejoin="round"
              />
              <path
                d="M 204 157 L 217 176 L 207 172 L 201 162 Z"
                fill="url(#bow-grad)"
                stroke="#3A2B56"
                stroke-width="2.8"
                stroke-linejoin="round"
              />
              <!-- Left bow loop -->
              <path
                d="M 198 155
                   C 188 145, 174 146, 173 156
                   C 172 166, 185 170, 198 160 Z"
                fill="url(#bow-grad)"
                stroke="#3A2B56"
                stroke-width="3.0"
                stroke-linejoin="round"
              />
              <path d="M 179 155 Q 186 156 193 158" stroke="#B92D5D" stroke-width="2" stroke-linecap="round" fill="none" opacity="0.65" />
              <ellipse cx="182" cy="151.5" rx="4.2" ry="1.8" transform="rotate(-12 182 151.5)" fill="#FFB3CB" opacity="0.8" />

              <!-- Right bow loop -->
              <path
                d="M 202 155
                   C 212 145, 226 146, 227 156
                   C 228 166, 215 170, 202 160 Z"
                fill="url(#bow-grad)"
                stroke="#3A2B56"
                stroke-width="3.0"
                stroke-linejoin="round"
              />
              <path d="M 221 155 Q 214 156 207 158" stroke="#B92D5D" stroke-width="2" stroke-linecap="round" fill="none" opacity="0.65" />
              <ellipse cx="218" cy="151.5" rx="4.2" ry="1.8" transform="rotate(12 218 151.5)" fill="#FFB3CB" opacity="0.8" />

              <!-- Center ribbon knot -->
              <rect
                x="194"
                y="150.5"
                width="12"
                height="12"
                rx="5"
                fill="#FF74A0"
                stroke="#3A2B56"
                stroke-width="2.8"
              />
              <circle cx="198.5" cy="154" r="2" fill="#FFC2D6" opacity="0.85" />
            </g>
          </g>

          <!-- HEAD GROUP (2.5D cursor parallax + gentle tilt) -->
          <g id="rig-head">

            <!-- WHITE FRILLY SCALLOPED MAID HEADDRESS (Exact icon silhouette!) -->
            <g id="rig-headdress">
              <!-- Outer scalloped lace frills (7 plump arcs across crown) -->
              <path
                d="M 142 57
                   C 135 48, 141 36, 151 37
                   C 150 26, 162 19, 172 24
                   C 175 13, 190 10, 196 18
                   C 202 10, 218 11, 222 22
                   C 233 17, 246 24, 246 35
                   C 256 35, 263 45, 257 55
                   L 246 58
                   C 232 37, 168 37, 154 58 Z"
                fill="url(#white-cloth-grad)"
                stroke="#3A2B56"
                stroke-width="3.5"
                stroke-linejoin="round"
              />
              <!-- Inner curved white headband rim -->
              <path
                d="M 146 61
                   C 162 34, 238 34, 254 61
                   L 246 68
                   C 232 45, 168 45, 154 68 Z"
                fill="#FFFFFF"
                stroke="#3A2B56"
                stroke-width="3.3"
                stroke-linejoin="round"
              />
              <!-- Delicate scallop stitch indentation accents -->
              <path
                d="M 157 42 Q 163 34 172 34 M 182 30 Q 191 25 200 28 M 208 28 Q 218 27 226 33 M 235 37 Q 242 40 245 47"
                fill="none"
                stroke="#DDD6F3"
                stroke-width="1.6"
                stroke-linecap="round"
              />
            </g>

            <!-- Soft ears tucked subtly behind side locks -->
            <ellipse cx="151" cy="100" rx="6.5" ry="9" fill="#FAD8C4" stroke="#3A2B56" stroke-width="2.8" />
            <ellipse cx="249" cy="100" rx="6.5" ry="9" fill="#FAD8C4" stroke="#3A2B56" stroke-width="2.8" />

            <!-- FACE BASE -->
            <path
              d="M 153 84
                 C 153 56, 174 44, 200 44
                 C 226 44, 247 56, 247 84
                 C 247 110, 237 127, 217 135
                 C 208 138.5, 192 138.5, 183 135
                 C 163 127, 153 110, 153 84 Z"
              fill="url(#skin-grad)"
              stroke="#3A2B56"
              stroke-width="3.5"
              stroke-linejoin="round"
            />

            <!-- Soft forehead shadow under bangs -->
            <path
              d="M 156 79 Q 178 72 200 76 Q 222 72 244 79 L 242 64 Q 200 50 158 64 Z"
              fill="#F1C7B1"
              opacity="0.42"
            />

            <!-- CHEEK BLUSH -->
            <g id="rig-blush" opacity="0.92">
              <ellipse cx="166" cy="113" rx="12" ry="6.2" fill="url(#blush-grad)" />
              <path d="M 161 114.5 L 164 111 M 166.5 114.5 L 169.5 111" stroke="#F06B92" stroke-width="1.45" stroke-linecap="round" opacity="0.72" />

              <ellipse cx="234" cy="113" rx="12" ry="6.2" fill="url(#blush-grad)" />
              <path d="M 230.5 114.5 L 233.5 111 M 236 114.5 L 239 111" stroke="#F06B92" stroke-width="1.45" stroke-linecap="round" opacity="0.72" />
            </g>

            <!-- EYES GROUP -->
            <g id="rig-eyes">
              <!-- EYEBROWS -->
              <g id="rig-brows">
                <path id="brow-left" d="M 167 78 Q 177 74.5 186 77.5" fill="none" stroke="#3A2B56" stroke-width="2.5" stroke-linecap="round" />
                <path id="brow-right" d="M 214 77.5 Q 223 74.5 233 78" fill="none" stroke="#3A2B56" stroke-width="2.5" stroke-linecap="round" />
              </g>

              <!-- LEFT EYE: OPEN SAPPHIRE ANIME EYE -->
              <g id="left-eye-open">
                <!-- Sclera -->
                <ellipse cx="177" cy="98" rx="13.5" ry="15" fill="#FFFFFF" />
                <!-- Top sclera ambient shadow -->
                <path d="M 163 92 Q 177 83 191 92 L 191 84 L 163 84 Z" fill="#D9E6FF" clip-path="url(#left-eye-clip)" />
                <!-- Moving iris + pupil + star catchlights -->
                <g id="left-pupil-group" clip-path="url(#left-eye-clip)">
                  <ellipse cx="177.5" cy="99" rx="10.4" ry="12.2" fill="url(#iris-grad)" stroke="#163578" stroke-width="1.3" />
                  <!-- Inner luminous lower crescent -->
                  <path d="M 170.5 103.5 Q 177.5 110.5 184.5 103.5 Q 177.5 107.2 170.5 103.5 Z" fill="#9CF0FF" opacity="0.88" />
                  <!-- Deep navy pupil -->
                  <ellipse cx="177.5" cy="98.5" rx="5.2" ry="6.2" fill="#181F44" />
                  <!-- Crisp white anime catchlights -->
                  <circle cx="173" cy="92.5" r="4.1" fill="#FFFFFF" />
                  <circle cx="182.2" cy="104.2" r="2.1" fill="#FFFFFF" opacity="0.95" />
                  <circle cx="183" cy="93.5" r="1.3" fill="#E0F7FF" opacity="0.85" />
                </g>
                <!-- Sculpted upper eyelash -->
                <path
                  d="M 161.5 94.5
                     C 164 82, 188 81, 191 93.5
                     C 186.5 87.5, 168 87.5, 163.5 96 Z"
                  fill="#3A2B56"
                />
                <!-- Cute outer lash flick -->
                <path d="M 163 91 L 159.5 88.5" stroke="#3A2B56" stroke-width="2.4" stroke-linecap="round" />
                <!-- Soft lower lash rim -->
                <path d="M 167.5 111.5 Q 177 115 186.5 111.5" fill="none" stroke="#3A2B56" stroke-width="1.9" stroke-linecap="round" />
              </g>

              <!-- LEFT EYE: HAPPY / BLINK ARC -->
              <g id="left-eye-closed" style="display: none;">
                <path
                  d="M 164 100.5 Q 177 88.5 190 100.5"
                  fill="none"
                  stroke="#3A2B56"
                  stroke-width="3.6"
                  stroke-linecap="round"
                />
                <path d="M 165.5 99 L 161 96" stroke="#3A2B56" stroke-width="2.4" stroke-linecap="round" />
              </g>

              <!-- RIGHT EYE: OPEN SAPPHIRE ANIME EYE -->
              <g id="right-eye-open" style="display: none;">
                <ellipse cx="223" cy="98" rx="13.5" ry="15" fill="#FFFFFF" />
                <path d="M 209 92 Q 223 83 237 92 L 237 84 L 209 84 Z" fill="#D9E6FF" clip-path="url(#right-eye-clip)" />
                <g id="right-pupil-group" clip-path="url(#right-eye-clip)">
                  <ellipse cx="222.5" cy="99" rx="10.4" ry="12.2" fill="url(#iris-grad)" stroke="#163578" stroke-width="1.3" />
                  <path d="M 215.5 103.5 Q 222.5 110.5 229.5 103.5 Q 222.5 107.2 215.5 103.5 Z" fill="#9CF0FF" opacity="0.88" />
                  <ellipse cx="222.5" cy="98.5" rx="5.2" ry="6.2" fill="#181F44" />
                  <circle cx="218" cy="92.5" r="4.1" fill="#FFFFFF" />
                  <circle cx="227.2" cy="104.2" r="2.1" fill="#FFFFFF" opacity="0.95" />
                  <circle cx="228" cy="93.5" r="1.3" fill="#E0F7FF" opacity="0.85" />
                </g>
                <path
                  d="M 238.5 94.5
                     C 236 82, 212 81, 209 93.5
                     C 213.5 87.5, 232 87.5, 236.5 96 Z"
                  fill="#3A2B56"
                />
                <path d="M 237 91 L 240.5 88.5" stroke="#3A2B56" stroke-width="2.4" stroke-linecap="round" />
                <path d="M 213.5 111.5 Q 223 115 232.5 111.5" fill="none" stroke="#3A2B56" stroke-width="1.9" stroke-linecap="round" />
              </g>

              <!-- RIGHT EYE: SIGNATURE APP-ICON WINK / HAPPY ARC -->
              <g id="right-eye-wink">
                <path
                  d="M 210 100.5 Q 223 87.5 236 100.5"
                  fill="none"
                  stroke="#3A2B56"
                  stroke-width="3.7"
                  stroke-linecap="round"
                />
                <path d="M 234.5 98.5 L 239.5 95" stroke="#3A2B56" stroke-width="2.6" stroke-linecap="round" />
              </g>
            </g>

            <!-- TINY ANIME NOSE -->
            <path d="M 199.5 109.5 Q 201 111.5 199 112.8" fill="none" stroke="#C58E7B" stroke-width="1.7" stroke-linecap="round" />

            <!-- MOUTH EXPRESSIONS -->
            <g id="rig-mouth">
              <!-- Cheerful open smile (exact app-icon expression!) -->
              <g id="mouth-smile">
                <path
                  d="M 190 119.5 Q 200 121.5 210 119.5 C 209 129.5, 191 129.5, 190 119.5 Z"
                  fill="#7D2445"
                  stroke="#3A2B56"
                  stroke-width="2.4"
                  stroke-linejoin="round"
                />
                <path d="M 193.5 124.2 Q 200 121.8 206.5 124.2 Q 200 128.5 193.5 124.2 Z" fill="#FF799D" />
              </g>

              <!-- Big celebratory grin -->
              <g id="mouth-happy" style="display: none;">
                <path
                  d="M 187.5 118.5 Q 200 121 212.5 118.5 C 211 131.5, 189 131.5, 187.5 118.5 Z"
                  fill="#7D2445"
                  stroke="#3A2B56"
                  stroke-width="2.4"
                  stroke-linejoin="round"
                />
                <path d="M 191 120.5 Q 200 122 209 120.5 L 208 122.4 Q 200 123.6 192 122.4 Z" fill="#FFFFFF" />
                <path d="M 192.5 125.5 Q 200 122.5 207.5 125.5 Q 200 130.5 192.5 125.5 Z" fill="#FF799D" />
              </g>

              <!-- Playful surprised 'o' on tap -->
              <g id="mouth-surprised" style="display: none;">
                <ellipse cx="200" cy="123" rx="5.5" ry="6.2" fill="#84274A" stroke="#3A2B56" stroke-width="2.4" />
                <ellipse cx="200" cy="125.2" rx="3.4" ry="2.6" fill="#FF799D" />
              </g>
            </g>

            <!-- FRONT HAIR: PURPLE CROWN + SWEPT BANGS + SIDE LOCKS -->
            <g id="rig-front-hair">
              <!-- Main swept bangs & upper crown -->
              <path
                d="M 145 78
                   C 146 46, 170 34, 200 34
                   C 230 34, 254 46, 255 78
                   C 251 70, 245 64, 239 62
                   C 238 72, 234 80, 224 85
                   C 228 74, 227 66, 222 59
                   C 215 73, 203 82, 187 86
                   C 194 75, 195 66, 190 59
                   C 182 71, 171 78, 159 80
                   C 163 72, 163 66, 159 61
                   C 153 66, 148 72, 145 78 Z"
                fill="url(#hair-main-grad)"
                stroke="#3A2B56"
                stroke-width="3.4"
                stroke-linejoin="round"
              />

              <!-- Glossy anime lilac sheen across crown (matches icon highlight!) -->
              <path
                d="M 164 54 Q 200 42 236 54 Q 200 49 164 54 Z"
                fill="url(#hair-highlight-grad)"
              />
              <ellipse cx="182" cy="49" rx="10" ry="3.2" transform="rotate(-12 182 49)" fill="#DDD2FF" opacity="0.72" />
              <circle cx="198" cy="46.5" r="2.2" fill="#EEE8FF" opacity="0.78" />

              <!-- Left framing side lock -->
              <g id="rig-sidelock-left">
                <path
                  d="M 152 62
                     C 144 82, 143 114, 151 142
                     C 157 125, 160 98, 158 74 Z"
                  fill="url(#hair-main-grad)"
                  stroke="#3A2B56"
                  stroke-width="3.1"
                  stroke-linejoin="round"
                />
                <path d="M 151 77 C 149 95, 149 112, 152 126" stroke="#A68DF0" stroke-width="2" stroke-linecap="round" fill="none" opacity="0.7" />
              </g>

              <!-- Right framing side lock -->
              <g id="rig-sidelock-right">
                <path
                  d="M 248 62
                     C 256 82, 257 114, 249 142
                     C 243 125, 240 98, 242 74 Z"
                  fill="url(#hair-main-grad)"
                  stroke="#3A2B56"
                  stroke-width="3.1"
                  stroke-linejoin="round"
                />
                <path d="M 249 77 C 251 95, 251 112, 248 126" stroke="#A68DF0" stroke-width="2" stroke-linecap="round" fill="none" opacity="0.7" />
              </g>
            </g>
          </g>

          <!-- HAND + MINT MICROFIBER CLEANING CLOTH (Interactive wiping rig!) -->
          <g id="rig-cloth-hand">
            <!-- Underside folded flap of microfiber cloth -->
            <path
              d="M 247 148
                 C 258 158, 279 156, 286 144
                 C 278 140, 260 140, 247 148 Z"
              fill="url(#cloth-fold-grad)"
              stroke="#3A2B56"
              stroke-width="3.0"
              stroke-linejoin="round"
            />

            <!-- Main plush square mint microfiber cloth -->
            <path
              d="M 241 116
                 C 254 109, 273 110, 283 117
                 C 289 126, 290 138, 286 146
                 C 272 141, 254 143, 243 150
                 C 238 139, 238 126, 241 116 Z"
              fill="url(#cloth-grad)"
              stroke="#3A2B56"
              stroke-width="3.2"
              stroke-linejoin="round"
            />

            <!-- Cute dashed microfiber stitch hem (just like app-icon.png!) -->
            <path
              d="M 246 119 C 256 114, 270 115, 279 120 C 283 127, 284 136, 281 142"
              fill="none"
              stroke="#3BA39B"
              stroke-width="1.9"
              stroke-dasharray="4.2 3.2"
              stroke-linecap="round"
            />

            <!-- Glossy white microfiber highlight pill -->
            <path
              d="M 248 124 Q 254 119.5 262 120.5"
              fill="none"
              stroke="#FFFFFF"
              stroke-width="4.2"
              stroke-linecap="round"
              opacity="0.88"
            />

            <!-- Cute anime hand gripping bottom of cloth -->
            <g id="rig-hand">
              <!-- Palm & curled fingers -->
              <path
                d="M 242 153
                   C 238 159, 243 168, 254 167
                   C 263 166, 268 159, 265 152
                   C 263 147, 257 147, 254 150
                   C 250 148, 245 149, 242 153 Z"
                fill="url(#skin-grad)"
                stroke="#3A2B56"
                stroke-width="3.0"
                stroke-linejoin="round"
              />
              <!-- Cute thumb tucked on cloth -->
              <path
                d="M 251 151 C 252 142, 262 142, 262 150 C 262 154, 256 156, 251 154 Z"
                fill="#FFEAD9"
                stroke="#3A2B56"
                stroke-width="2.8"
                stroke-linejoin="round"
              />
              <!-- Subtle finger creases -->
              <path d="M 245 158 Q 252 159 257 156" fill="none" stroke="#3A2B56" stroke-width="1.8" stroke-linecap="round" opacity="0.7" />
              <path d="M 246 162.5 Q 253 163 258 160.5" fill="none" stroke="#3A2B56" stroke-width="1.7" stroke-linecap="round" opacity="0.6" />
            </g>
          </g>
        </g>
      </svg>
    `;
  }

  /**
   * Helper: draws a crisp 4-point anime sparkle star on Canvas2D.
   */
  function drawFourPointStar(ctx, x, y, radius, rotation, color, alpha) {
    if (alpha <= 0.005 || radius <= 0.4) return;
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(rotation);
    ctx.globalAlpha = Math.max(0, Math.min(1, alpha));
    ctx.fillStyle = color;

    const inner = radius * 0.28;
    ctx.beginPath();
    ctx.moveTo(0, -radius);
    ctx.quadraticCurveTo(inner * 0.65, -inner * 0.65, radius, 0);
    ctx.quadraticCurveTo(inner * 0.65, inner * 0.65, 0, radius);
    ctx.quadraticCurveTo(-inner * 0.65, inner * 0.65, -radius, 0);
    ctx.quadraticCurveTo(-inner * 0.65, -inner * 0.65, 0, -radius);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  /**
   * Helper: draws a cute anime heart on Canvas2D for tap reactions.
   */
  function drawCuteHeart(ctx, x, y, size, rotation, color, alpha) {
    if (alpha <= 0.005 || size <= 0.5) return;
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(rotation);
    ctx.globalAlpha = Math.max(0, Math.min(1, alpha));
    ctx.fillStyle = color;

    const s = size;
    ctx.beginPath();
    ctx.moveTo(0, s * 0.35);
    ctx.bezierCurveTo(-s, -s * 0.25, -s * 0.9, -s * 1.05, 0, -s * 0.38);
    ctx.bezierCurveTo(s * 0.9, -s * 1.05, s, -s * 0.25, 0, s * 0.35);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  /**
   * AnimeMaidStageApp
   * Orchestrates the Live2D-style SVG maid character rig and HiDPI Canvas2D
   * sparkle, bokeh, cleaning barrier, and wipe-trail effects.
   */
  class AnimeMaidStageApp {
    constructor(container, options = {}) {
      if (!container) {
        throw new Error("AnimeMaidStageApp requires a valid container element.");
      }

      this.container = container;
      this.bgCanvas = container.querySelector("#bg-canvas");
      this.maidLayer = container.querySelector("#maid-layer");
      this.fgCanvas = container.querySelector("#fg-canvas");
      this.onBuddyTapped = typeof options.onBuddyTapped === "function" ? options.onBuddyTapped : null;

      const prefersDark =
        typeof window.matchMedia === "function"
          ? window.matchMedia("(prefers-color-scheme: dark)").matches
          : true;
      this.theme = VALID_THEMES.has(options.theme) ? options.theme : prefersDark ? "dark" : "light";
      this.state = "idle";

      this._isDisposed = false;
      this._rafId = null;
      this._lastTimestamp = 0;
      this._elapsed = 0;
      this._width = 400;
      this._height = 206;
      this._dpr = Math.min(window.devicePixelRatio || 1, 2);

      // Pointer tracking (normalized -1..1)
      this._pointerTargetX = 0;
      this._pointerTargetY = 0;
      this._pointerX = 0;
      this._pointerY = 0;

      // Spring squash-and-stretch + impulse state
      this._bounce = 0;
      this._bounceVel = 0;
      this._tapTimer = 0;
      this._wipeBoost = 0;
      this._shieldPulse = 0;
      this._shieldAlpha = 0;

      // Blink & wink state machine (defaults to periodic signature app-icon wink!)
      this._blinkTimer = 2.4;
      this._blinkDuration = 0;
      this._winkTimer = 3.2; // Starts with her iconic wink for ~3.2s on launch!
      this._nextWinkCooldown = 5.5;

      // Secondary hair lag
      this._hairLagX = 0;
      this._hairLagY = 0;

      // Particle pools
      this._bokeh = [];
      this._ambientStars = [];
      this._burstParticles = [];
      this._shieldRipples = [];
      this._wipeTrails = [];
      this._celebrationTimer = null;

      this._initDOM();
      this._initAmbientParticles();
      this._applyThemeToDOM();
      this._bindEvents();
      this._handleResize();

      this._lastTimestamp = performance.now();
      this._rafId = window.requestAnimationFrame(this._boundAnimate);
    }

    _initDOM() {
      this.maidLayer.innerHTML = buildMaidSVGMarkup();
      this.svg = this.maidLayer.querySelector("#maid-svg");

      this.els = {
        root: this.svg.querySelector("#rig-root"),
        backHair: this.svg.querySelector("#rig-back-hair"),
        torso: this.svg.querySelector("#rig-torso"),
        bow: this.svg.querySelector("#rig-bow"),
        head: this.svg.querySelector("#rig-head"),
        headdress: this.svg.querySelector("#rig-headdress"),
        blush: this.svg.querySelector("#rig-blush"),
        brows: this.svg.querySelector("#rig-brows"),
        leftEyeOpen: this.svg.querySelector("#left-eye-open"),
        leftEyeClosed: this.svg.querySelector("#left-eye-closed"),
        rightEyeOpen: this.svg.querySelector("#right-eye-open"),
        rightEyeWink: this.svg.querySelector("#right-eye-wink"),
        leftPupil: this.svg.querySelector("#left-pupil-group"),
        rightPupil: this.svg.querySelector("#right-pupil-group"),
        mouthSmile: this.svg.querySelector("#mouth-smile"),
        mouthHappy: this.svg.querySelector("#mouth-happy"),
        mouthSurprised: this.svg.querySelector("#mouth-surprised"),
        sideLockLeft: this.svg.querySelector("#rig-sidelock-left"),
        sideLockRight: this.svg.querySelector("#rig-sidelock-right"),
        clothHand: this.svg.querySelector("#rig-cloth-hand"),
      };

      this.bgCtx = this.bgCanvas.getContext("2d");
      this.fgCtx = this.fgCanvas.getContext("2d");
    }

    _initAmbientParticles() {
      // Soft floating bokeh circles inspired by docs/assets/app-icon.png
      const bokehSeeds = [
        { nx: 0.14, ny: 0.26, r: 16, speed: 0.35, phase: 0.4, ci: 0 },
        { nx: 0.24, ny: 0.72, r: 11, speed: 0.42, phase: 1.9, ci: 1 },
        { nx: 0.84, ny: 0.24, r: 14, speed: 0.32, phase: 3.1, ci: 2 },
        { nx: 0.88, ny: 0.74, r: 18, speed: 0.28, phase: 4.5, ci: 3 },
        { nx: 0.08, ny: 0.56, r: 9, speed: 0.48, phase: 2.3, ci: 1 },
        { nx: 0.75, ny: 0.16, r: 8, speed: 0.50, phase: 5.2, ci: 0 },
      ];
      this._bokeh = bokehSeeds;

      // Iconic 4-point white & pastel sparkles framing the maid (like app-icon.png!)
      const starSeeds = [
        { nx: 0.19, ny: 0.28, size: 13.5, speed: 2.1, phase: 0.2, ci: 0 },
        { nx: 0.82, ny: 0.22, size: 16.5, speed: 1.8, phase: 1.4, ci: 0 },
        { nx: 0.85, ny: 0.54, size: 10.5, speed: 2.6, phase: 2.8, ci: 1 },
        { nx: 0.14, ny: 0.62, size: 8.5, speed: 2.4, phase: 3.9, ci: 2 },
        { nx: 0.29, ny: 0.16, size: 6.5, speed: 3.1, phase: 5.1, ci: 3 },
        { nx: 0.72, ny: 0.42, size: 6.0, speed: 2.9, phase: 0.9, ci: 1 },
      ];
      this._ambientStars = starSeeds;
    }

    _applyThemeToDOM() {
      document.body.setAttribute("data-theme", this.theme);
    }

    _bindEvents() {
      this._boundAnimate = this._animate.bind(this);
      this._boundResize = this._handleResize.bind(this);
      this._boundPointerMove = this._handlePointerMove.bind(this);
      this._boundPointerLeave = this._handlePointerLeave.bind(this);
      this._boundPointerDown = this._handlePointerDown.bind(this);

      if (typeof ResizeObserver === "function") {
        this._resizeObserver = new ResizeObserver(this._boundResize);
        this._resizeObserver.observe(this.container);
      }
      window.addEventListener("resize", this._boundResize, { passive: true });
      this.maidLayer.addEventListener("pointermove", this._boundPointerMove, { passive: true });
      this.maidLayer.addEventListener("pointerleave", this._boundPointerLeave, { passive: true });
      this.maidLayer.addEventListener("pointerdown", this._boundPointerDown);
    }

    _handleResize() {
      if (this._isDisposed) return;
      const rect = this.container.getBoundingClientRect();
      this._width = Math.max(1, Math.floor(rect.width || window.innerWidth || 400));
      this._height = Math.max(1, Math.floor(rect.height || window.innerHeight || 206));
      this._dpr = Math.min(window.devicePixelRatio || 1, 2);

      for (const canvas of [this.bgCanvas, this.fgCanvas]) {
        canvas.width = Math.round(this._width * this._dpr);
        canvas.height = Math.round(this._height * this._dpr);
      }
    }

    _handlePointerMove(event) {
      if (this._isDisposed) return;
      const rect = this.container.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return;

      const nx = ((event.clientX - rect.left) / rect.width) * 2 - 1;
      const ny = ((event.clientY - rect.top) / rect.height) * 2 - 1;
      this._pointerTargetX = Math.max(-1, Math.min(1, nx));
      this._pointerTargetY = Math.max(-1, Math.min(1, ny));

      const hoveringMaid = Math.abs(nx) < 0.45 && ny > -0.85 && ny < 0.85;
      this.maidLayer.classList.toggle("interactive-hover", hoveringMaid);
    }

    _handlePointerLeave() {
      if (this._isDisposed) return;
      this._pointerTargetX = 0;
      this._pointerTargetY = 0;
      this.maidLayer.classList.remove("interactive-hover");
    }

    _handlePointerDown(event) {
      if (this._isDisposed) return;
      const rect = this.container.getBoundingClientRect();
      const nx = rect.width > 0 ? ((event.clientX - rect.left) / rect.width) * 2 - 1 : 0;
      if (Math.abs(nx) > 0.65) return;

      this._bounceVel += 4.8;
      this._tapTimer = 1.05;
      this._winkTimer = 1.45;
      this._wipeBoost = Math.min(1.0, this._wipeBoost + 0.55);

      const cx = this._width * 0.5;
      const cy = this._height * 0.44;
      this._emitSparkleBurst(cx, cy, 10, "tap", true);

      if (this.onBuddyTapped) {
        this.onBuddyTapped();
      }
    }

    setState(stateName) {
      if (this._isDisposed || !VALID_STATES.has(stateName)) return;
      this.state = stateName;

      if (this._celebrationTimer !== null) {
        window.clearTimeout(this._celebrationTimer);
        this._celebrationTimer = null;
      }

      const cx = this._width * 0.5;
      const cy = this._height * 0.46;

      if (stateName === "cleaning") {
        this._bounceVel += 3.6;
        this._shieldPulse = 1.0;
        this._winkTimer = 1.6;
        this._emitShieldRipple(cx, cy, 1.0);
        this._emitSparkleBurst(cx, cy, 14, "cleaning", false);
      } else if (stateName === "celebrating") {
        this._bounceVel += 5.4;
        this._emitSparkleBurst(cx, cy, 24, "celebrating", true);
        this._celebrationTimer = window.setTimeout(() => {
          if (this._isDisposed || this.state !== "celebrating") return;
          this._emitSparkleBurst(this._width * 0.5, this._height * 0.42, 18, "celebrating", true);
        }, 420);
      } else {
        this._winkTimer = 2.0;
      }
    }

    triggerBlockedInput(kind = "keyboard") {
      if (this._isDisposed) return;
      const isPointer = kind === "pointer";
      const cx = this._width * 0.5 + (Math.random() - 0.5) * 32;
      const cy = this._height * 0.46 + (Math.random() - 0.5) * 18;

      this._bounceVel += isPointer ? 3.2 : 2.6;
      this._wipeBoost = 1.0;
      this._shieldPulse = 1.0;
      this._winkTimer = Math.max(this._winkTimer, 0.9);

      this._emitShieldRipple(this._width * 0.5, this._height * 0.46, isPointer ? 1.1 : 0.9);
      this._emitSparkleBurst(cx, cy, isPointer ? 11 : 9, "cleaning", false);
    }

    setTheme(themeName) {
      if (this._isDisposed || !VALID_THEMES.has(themeName)) return;
      this.theme = themeName;
      this._applyThemeToDOM();
    }

    _emitShieldRipple(x, y, strength) {
      this._shieldRipples.push({
        x,
        y,
        age: 0,
        life: 0.65,
        startR: 34,
        endR: Math.min(this._width, this._height) * (0.58 + strength * 0.14),
        strength,
      });
    }

    _emitSparkleBurst(x, y, count, paletteKey, includeHearts) {
      const colors = BURST_PALETTES[paletteKey] || BURST_PALETTES.idle;
      for (let i = 0; i < count; i++) {
        const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.55;
        const speed = 42 + Math.random() * 105;
        const isHeart = includeHearts && i % 4 === 0;
        this._burstParticles.push({
          x: x + (Math.random() - 0.5) * 36,
          y: y + (Math.random() - 0.5) * 24,
          vx: Math.cos(angle) * speed,
          vy: Math.sin(angle) * speed - (paletteKey === "celebrating" ? 55 : 22),
          gravity: paletteKey === "celebrating" ? 130 : 48,
          size: isHeart ? 5.5 + Math.random() * 4.5 : 4.5 + Math.random() * 7.5,
          rotation: Math.random() * Math.PI,
          spin: (Math.random() - 0.5) * 4.2,
          age: 0,
          life: 0.68 + Math.random() * 0.55,
          color: colors[i % colors.length],
          kind: isHeart ? "heart" : "star",
        });
      }
    }

    _updateRig(dt, t) {
      // Smooth cursor interpolation
      const follow = 1 - Math.exp(-8.5 * dt);
      this._pointerX += (this._pointerTargetX - this._pointerX) * follow;
      this._pointerY += (this._pointerTargetY - this._pointerY) * follow;

      // Spring-damper bounce physics
      const stiffness = 140;
      const damping = 13;
      const accel = -stiffness * this._bounce - damping * this._bounceVel;
      this._bounceVel += accel * dt;
      this._bounce += this._bounceVel * dt;

      // Secondary hair lag
      const hairFollow = 1 - Math.exp(-5.0 * dt);
      this._hairLagX += (this._pointerX - this._hairLagX) * hairFollow;
      this._hairLagY += (this._pointerY - this._hairLagY) * hairFollow;

      // Timers decay
      if (this._tapTimer > 0) this._tapTimer = Math.max(0, this._tapTimer - dt);
      if (this._wipeBoost > 0) this._wipeBoost = Math.max(0, this._wipeBoost - dt * 2.1);
      if (this._shieldPulse > 0) this._shieldPulse = Math.max(0, this._shieldPulse - dt * 2.4);

      const targetShieldAlpha = this.state === "cleaning" ? 1.0 : 0.0;
      this._shieldAlpha += (targetShieldAlpha - this._shieldAlpha) * (1 - Math.exp(-6.5 * dt));

      // Blinking & playful winking cadence
      if (this._winkTimer > 0) {
        this._winkTimer = Math.max(0, this._winkTimer - dt);
      } else if (this.state === "idle") {
        this._nextWinkCooldown -= dt;
        if (this._nextWinkCooldown <= 0) {
          this._winkTimer = 2.4;
          this._nextWinkCooldown = 5.5 + Math.random() * 4.0;
        }
      }

      if (this._blinkDuration > 0) {
        this._blinkDuration = Math.max(0, this._blinkDuration - dt);
      } else {
        this._blinkTimer -= dt;
        if (this._blinkTimer <= 0) {
          this._blinkDuration = 0.13;
          this._blinkTimer = 2.8 + Math.random() * 2.8;
        }
      }

      // Compute breathing, float, and squash-and-stretch
      const breathSpeed = this.state === "cleaning" ? 3.2 : this.state === "celebrating" ? 4.4 : 2.1;
      const floatY = Math.sin(t * breathSpeed) * (this.state === "celebrating" ? 4.2 : 2.5);
      const bounceLift = -Math.max(0, this._bounce) * 8.0;
      const squashY = 1 + this._bounce * 0.065;
      const squashX = 1 - this._bounce * 0.045;

      // Root transform anchored near bottom center (200, 195)
      this.els.root.setAttribute(
        "transform",
        `translate(200, ${(195 + floatY + bounceLift).toFixed(2)}) scale(${squashX.toFixed(4)}, ${squashY.toFixed(4)}) translate(-200, -195)`
      );

      // Head tilt + 2.5D parallax
      const idleTilt = Math.sin(t * 1.35) * 1.6;
      const stateTilt =
        this.state === "cleaning"
          ? Math.sin(t * 5.2) * 3.2
          : this.state === "celebrating"
            ? Math.sin(t * 7.2) * 4.2
            : 0;
      const headRot = idleTilt + stateTilt + this._pointerX * 4.8;
      const headShiftX = this._pointerX * 4.2;
      const headShiftY = this._pointerY * 2.4;

      this.els.head.setAttribute(
        "transform",
        `translate(${(200 + headShiftX).toFixed(2)}, ${(132 + headShiftY).toFixed(2)}) rotate(${headRot.toFixed(2)}) translate(-200, -132)`
      );

      // Back hair delayed sway
      const hairRot = -this._hairLagX * 3.0 + Math.sin(t * 1.6 - 0.6) * 1.4;
      this.els.backHair.setAttribute(
        "transform",
        `translate(200, 56) rotate(${hairRot.toFixed(2)}) translate(-200, -56)`
      );

      // Side locks spring flutter
      const lockSwing = Math.sin(t * 2.4) * 2.2 - this._hairLagX * 3.8 + this._bounce * 5.0;
      this.els.sideLockLeft.setAttribute(
        "transform",
        `translate(152, 65) rotate(${lockSwing.toFixed(2)}) translate(-152, -65)`
      );
      this.els.sideLockRight.setAttribute(
        "transform",
        `translate(248, 65) rotate(${(-lockSwing).toFixed(2)}) translate(-248, -65)`
      );

      // Coral-pink collar bow lively wiggle
      const bowRot = Math.sin(t * 3.0) * 1.8 + this._bounce * 6.0;
      this.els.bow.setAttribute(
        "transform",
        `translate(200, 156) rotate(${bowRot.toFixed(2)}) translate(-200, -156)`
      );

      // Smooth sapphire pupil cursor tracking
      const pupilX = this._pointerX * 3.2;
      const pupilY = this._pointerY * 2.4;
      this.els.leftPupil.setAttribute("transform", `translate(${pupilX.toFixed(2)}, ${pupilY.toFixed(2)})`);
      this.els.rightPupil.setAttribute("transform", `translate(${pupilX.toFixed(2)}, ${pupilY.toFixed(2)})`);

      // Expressions: eyes, blush, and mouth
      const isBlinking = this._blinkDuration > 0;
      const isCelebrating = this.state === "celebrating";
      const isWinking = !isCelebrating && (this._winkTimer > 0 || this._tapTimer > 0.15);

      this.els.leftEyeOpen.style.display = isCelebrating || isBlinking ? "none" : "inline";
      this.els.leftEyeClosed.style.display = isCelebrating || isBlinking ? "inline" : "none";

      this.els.rightEyeOpen.style.display = isCelebrating || isBlinking || isWinking ? "none" : "inline";
      this.els.rightEyeWink.style.display = isCelebrating || isBlinking || isWinking ? "inline" : "none";

      // Rosy blush intensifies when celebrating or tapped
      const blushOpacity = isCelebrating || this._tapTimer > 0 ? 1.0 : this.state === "cleaning" ? 0.94 : 0.85;
      this.els.blush.setAttribute("opacity", blushOpacity.toFixed(2));

      // Mouth selection
      const showSurprised = this._tapTimer > 0.58 && !isCelebrating;
      const showHappy = isCelebrating || (this._tapTimer > 0 && this._tapTimer <= 0.58);
      this.els.mouthSmile.style.display = !showSurprised && !showHappy ? "inline" : "none";
      this.els.mouthHappy.style.display = showHappy ? "inline" : "none";
      this.els.mouthSurprised.style.display = showSurprised ? "inline" : "none";

      // MINT MICROFIBER CLOTH & HAND ANIMATION
      let clothX = 0;
      let clothY = Math.sin(t * 2.5 + 0.5) * 3.2;
      let clothRot = Math.sin(t * 2.2) * 4.0;

      if (this.state === "cleaning") {
        // Enthusiastic figure-8 polishing stroke across front-right!
        const speed = 5.4 + this._wipeBoost * 4.5;
        const phase = t * speed;
        clothX = -18 + Math.sin(phase) * (24 + this._wipeBoost * 10);
        clothY = -8 + Math.sin(phase * 2) * 9.5;
        clothRot = -12 + Math.cos(phase) * 14;

        // Spawn subtle mint polish sparkle trail along wiping arc
        if (Math.random() < (0.35 + this._wipeBoost * 0.45)) {
          const stageScale = Math.min(this._width / 400, this._height / 220);
          const svgOriginX = (this._width - 400 * stageScale) * 0.5;
          const svgOriginY = (this._height - 220 * stageScale) * 0.5;
          const trailX = svgOriginX + (262 + clothX) * stageScale;
          const trailY = svgOriginY + (130 + clothY) * stageScale;
          this._wipeTrails.push({
            x: trailX + (Math.random() - 0.5) * 14,
            y: trailY + (Math.random() - 0.5) * 12,
            size: 3.5 + Math.random() * 4.5,
            age: 0,
            life: 0.42 + Math.random() * 0.2,
            color: Math.random() < 0.5 ? "#99F6E4" : "#FFFFFF",
          });
        }
      } else if (this.state === "celebrating") {
        // Joyful victorious wave!
        clothX = 6 + Math.sin(t * 8.2) * 7;
        clothY = -16 + Math.cos(t * 8.2) * 5;
        clothRot = 10 + Math.sin(t * 8.2) * 14;
      } else if (this._tapTimer > 0) {
        clothX = 4;
        clothY = -10 * Math.sin((this._tapTimer / 1.05) * Math.PI);
        clothRot = 10;
      }

      this.els.clothHand.setAttribute(
        "transform",
        `translate(${(260 + clothX).toFixed(2)}, ${(140 + clothY).toFixed(2)}) rotate(${clothRot.toFixed(2)}) translate(-260, -140)`
      );
    }

    _renderBackground(t) {
      const ctx = this.bgCtx;
      const w = this._width;
      const h = this._height;
      const cfg = THEME_CONFIG[this.theme];

      ctx.save();
      ctx.scale(this._dpr, this._dpr);
      ctx.clearRect(0, 0, w, h);

      // Soft central anime halo behind the maid
      const cx = w * 0.5;
      const cy = h * 0.48;
      const haloR = Math.max(w, h) * 0.44;
      const grad = ctx.createRadialGradient(cx, cy, haloR * 0.08, cx, cy, haloR);
      grad.addColorStop(0, cfg.auraCore);
      grad.addColorStop(0.55, cfg.auraMid);
      grad.addColorStop(1, cfg.auraOuter);
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, w, h);

      // Soft translucent bokeh orbs (matching app-icon.png aesthetic)
      for (const b of this._bokeh) {
        const bx = b.nx * w + Math.sin(t * b.speed + b.phase) * 7;
        const by = b.ny * h + Math.cos(t * b.speed * 0.85 + b.phase) * 5;
        ctx.beginPath();
        ctx.arc(bx, by, b.r, 0, Math.PI * 2);
        ctx.fillStyle = cfg.bokehColors[b.ci % cfg.bokehColors.length];
        ctx.fill();
      }

      // Twinkling 4-point anime stars flanking the maid
      for (const s of this._ambientStars) {
        const sx = s.nx * w + Math.sin(t * 0.6 + s.phase) * 3.5;
        const sy = s.ny * h + Math.cos(t * 0.75 + s.phase) * 3.0;
        const pulse = 0.68 + 0.32 * Math.sin(t * s.speed + s.phase);
        const boost = this.state === "celebrating" ? 1.2 : 1.0;
        drawFourPointStar(
          ctx,
          sx,
          sy,
          s.size * pulse * boost,
          Math.sin(t * 0.5 + s.phase) * 0.08,
          cfg.ambientStarColors[s.ci % cfg.ambientStarColors.length],
          0.55 + 0.42 * pulse
        );
      }

      ctx.restore();
    }

    _renderForeground(dt, t) {
      const ctx = this.fgCtx;
      const w = this._width;
      const h = this._height;
      const cfg = THEME_CONFIG[this.theme];

      ctx.save();
      ctx.scale(this._dpr, this._dpr);
      ctx.clearRect(0, 0, w, h);

      const cx = w * 0.5;
      const cy = h * 0.47;

      // Delicate magical lavender-mint cleaning barrier arc (when cleaning active)
      if (this._shieldAlpha > 0.01) {
        const radius = Math.min(w, h) * 0.42 + this._shieldPulse * 6;
        const alpha = this._shieldAlpha * (cfg.shieldAlpha + this._shieldPulse * 0.3);

        ctx.save();
        ctx.translate(cx, cy);

        // Outer soft dashed magic ring
        ctx.save();
        ctx.rotate(t * 0.35);
        ctx.strokeStyle = cfg.shieldPrimary;
        ctx.globalAlpha = alpha * 0.65;
        ctx.lineWidth = 1.6;
        ctx.setLineDash([12, 10, 4, 10]);
        ctx.beginPath();
        ctx.arc(0, 0, radius, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();

        // Counter-rotating inner lavender arc
        ctx.save();
        ctx.rotate(-t * 0.52);
        ctx.strokeStyle = cfg.shieldSecondary;
        ctx.globalAlpha = alpha * 0.5;
        ctx.lineWidth = 1.3;
        ctx.setLineDash([20, 16]);
        ctx.beginPath();
        ctx.arc(0, 0, radius * 0.9, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();

        // 4 orbiting sparkling stars on the barrier ring
        for (let i = 0; i < 4; i++) {
          const a = t * 0.85 + (i * Math.PI) / 2;
          const ox = Math.cos(a) * radius;
          const oy = Math.sin(a) * radius * 0.88;
          drawFourPointStar(
            ctx,
            ox,
            oy,
            5.5 + Math.sin(t * 6 + i) * 1.6,
            a,
            i % 2 === 0 ? "#FFFFFF" : cfg.shieldPrimary,
            this._shieldAlpha * 0.9
          );
        }

        ctx.restore();
      }

      // Shield pulse ripples on blocked inputs
      for (let i = this._shieldRipples.length - 1; i >= 0; i--) {
        const r = this._shieldRipples[i];
        r.age += dt;
        const p = r.age / r.life;
        if (p >= 1) {
          this._shieldRipples.splice(i, 1);
          continue;
        }
        const eased = 1 - Math.pow(1 - p, 3);
        const rad = r.startR + (r.endR - r.startR) * eased;
        const a = (1 - p) * 0.68;

        ctx.save();
        ctx.strokeStyle = cfg.shieldPrimary;
        ctx.globalAlpha = a;
        ctx.lineWidth = 2.6 * (1 - p * 0.6);
        ctx.beginPath();
        ctx.arc(r.x, r.y, rad, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }

      // Shimmering mint polish wipe trails
      for (let i = this._wipeTrails.length - 1; i >= 0; i--) {
        const tr = this._wipeTrails[i];
        tr.age += dt;
        const p = tr.age / tr.life;
        if (p >= 1) {
          this._wipeTrails.splice(i, 1);
          continue;
        }
        const fade = Math.sin(p * Math.PI);
        drawFourPointStar(ctx, tr.x, tr.y - p * 8, tr.size * fade, p * 1.4, tr.color, fade * 0.88);
      }

      // Burst sparkles & cute hearts (tap, blocked input, celebration)
      for (let i = this._burstParticles.length - 1; i >= 0; i--) {
        const pt = this._burstParticles[i];
        pt.age += dt;
        const p = pt.age / pt.life;
        if (p >= 1) {
          this._burstParticles.splice(i, 1);
          continue;
        }

        const drag = Math.exp(-2.1 * dt);
        pt.vx *= drag;
        pt.vy = pt.vy * drag + pt.gravity * dt;
        pt.x += pt.vx * dt;
        pt.y += pt.vy * dt;
        pt.rotation += pt.spin * dt;

        const popIn = Math.min(1, p / 0.14);
        const fadeOut = 1 - Math.pow(Math.max(0, (p - 0.45) / 0.55), 1.8);
        const alpha = popIn * fadeOut;

        if (pt.kind === "heart") {
          drawCuteHeart(ctx, pt.x, pt.y, pt.size * popIn, pt.rotation * 0.25, pt.color, alpha);
        } else {
          drawFourPointStar(ctx, pt.x, pt.y, pt.size * popIn, pt.rotation, pt.color, alpha);
        }
      }

      ctx.restore();
    }

    _animate(timestamp) {
      if (this._isDisposed) return;
      this._rafId = window.requestAnimationFrame(this._boundAnimate);

      const rawDt = (timestamp - this._lastTimestamp) / 1000;
      this._lastTimestamp = timestamp;
      const dt = Math.min(Math.max(rawDt, 0.001), 0.05);
      this._elapsed += dt;

      this._updateRig(dt, this._elapsed);
      this._renderBackground(this._elapsed);
      this._renderForeground(dt, this._elapsed);
    }

    dispose() {
      if (this._isDisposed) return;
      this._isDisposed = true;

      if (this._rafId !== null) {
        window.cancelAnimationFrame(this._rafId);
        this._rafId = null;
      }
      if (this._celebrationTimer !== null) {
        window.clearTimeout(this._celebrationTimer);
        this._celebrationTimer = null;
      }
      if (this._resizeObserver) {
        this._resizeObserver.disconnect();
        this._resizeObserver = null;
      }

      window.removeEventListener("resize", this._boundResize);
      this.maidLayer.removeEventListener("pointermove", this._boundPointerMove);
      this.maidLayer.removeEventListener("pointerleave", this._boundPointerLeave);
      this.maidLayer.removeEventListener("pointerdown", this._boundPointerDown);
    }
  }

  global.CleaningTimeScene = Object.freeze({
    AnimeMaidStageApp,
  });
})(window);
