/* global THREE */
/**
 * CleaningTime — Offline 3D Sparkle Buddy Stage
 *
 * Modular OOP Three.js classes designed for a transparent macOS WKWebView:
 *   - ProceduralEnvFactory : Offline studio reflection environment via PMREMGenerator
 *   - LightingRig          : Theme-aware & state-reactive studio + rim lighting
 *   - BuddyCharacter       : Tactile liquid-glass mascot with blinking/happy eyes,
 *                            spring squash-and-stretch, halo sparkles, and cleaning shield
 *   - BubbleSystem         : Ambient rising iridescent soap bubbles + blocked-input bursts
 *   - SparkleBurstSystem   : 3D 4-point diamond star bursts & celebration shower
 *   - CleaningStageApp     : Main renderer, camera, ResizeObserver, pointer/tap & bridge controller
 */
(function (global) {
  "use strict";

  const VALID_STATES = new Set(["idle", "cleaning", "celebrating"]);
  const VALID_THEMES = new Set(["dark", "light"]);

  /**
   * Unified brand palette aligned with CleaningTime Visual Design Spec.
   */
  const THEME_PALETTES = Object.freeze({
    dark: {
      bodyGradientStops: [
        [0.0, "#7DD3FC"],
        [0.36, "#38BDF8"],
        [0.72, "#2DD4BF"],
        [1.0, "#0EA5E9"],
      ],
      bodyEmissive: 0x0ea5e9,
      bodyEmissiveIntensity: 0.22,
      bodySheen: 0xe0f2fe,
      bodyEnvIntensity: 1.3,
      cheekColor: 0x7dd3fc,
      cheekEmissive: 0x5eead4,
      cheekOpacity: 0.56,
      rimColorA: 0x38bdf8,
      rimColorB: 0x2dd4bf,
      rimIntensityA: 3.1,
      rimIntensityB: 2.6,
      keyIntensity: 2.0,
      fillIntensity: 1.05,
      hemiIntensity: 1.15,
      hemiSky: 0xe0f2fe,
      hemiGround: 0x0b1220,
      fresnelColor: 0x7dd3fc,
      fresnelOpacity: 0.42,
      shadowColor: "#020617",
      shadowOpacity: 0.22,
      bubbleTint: 0xe0f2fe,
      bubbleOpacity: 0.34,
      exposure: 1.14,
    },
    light: {
      bodyGradientStops: [
        [0.0, "#38BDF8"],
        [0.38, "#0EA5E9"],
        [0.74, "#14B8A6"],
        [1.0, "#0284C7"],
      ],
      bodyEmissive: 0x0284c7,
      bodyEmissiveIntensity: 0.14,
      bodySheen: 0xf0f9ff,
      bodyEnvIntensity: 1.18,
      cheekColor: 0x5eead4,
      cheekEmissive: 0x38bdf8,
      cheekOpacity: 0.48,
      rimColorA: 0x0ea5e9,
      rimColorB: 0x14b8a6,
      rimIntensityA: 2.1,
      rimIntensityB: 1.85,
      keyIntensity: 2.35,
      fillIntensity: 1.25,
      hemiIntensity: 1.35,
      hemiSky: 0xffffff,
      hemiGround: 0x94a3b8,
      fresnelColor: 0x38bdf8,
      fresnelOpacity: 0.28,
      shadowColor: "#0F172A",
      shadowOpacity: 0.32,
      bubbleTint: 0xbae6fd,
      bubbleOpacity: 0.42,
      exposure: 1.08,
    },
  });

  const SPARKLE_COLORS = Object.freeze({
    idle: [0xe0f2fe, 0x38bdf8, 0x2dd4bf],
    cleaning: [0xe0f2fe, 0x2dd4bf, 0x14b8a6, 0x38bdf8],
    celebrating: [0xfbbf24, 0xfde68a, 0x38bdf8, 0x2dd4bf, 0xe0f2fe],
  });

  /**
   * Builds a crisp, faceted 3D 4-point diamond star BufferGeometry.
   * Zero external assets required; catches specular highlights cleanly.
   */
  function createFourPointStarGeometry(outerRadius = 0.14, innerRadius = 0.044, thickness = 0.042) {
    const positions = [];
    const profile = [];

    for (let i = 0; i < 8; i++) {
      const angle = (i * Math.PI) / 4;
      const r = i % 2 === 0 ? outerRadius : innerRadius;
      profile.push([Math.cos(angle) * r, Math.sin(angle) * r]);
    }

    const frontCenter = [0, 0, thickness];
    const backCenter = [0, 0, -thickness];

    for (let i = 0; i < 8; i++) {
      const a = profile[i];
      const b = profile[(i + 1) % 8];

      // Front face triangle
      positions.push(
        frontCenter[0], frontCenter[1], frontCenter[2],
        a[0], a[1], 0,
        b[0], b[1], 0
      );

      // Back face triangle (reversed winding)
      positions.push(
        backCenter[0], backCenter[1], backCenter[2],
        b[0], b[1], 0,
        a[0], a[1], 0
      );
    }

    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
    geometry.computeVertexNormals();
    return geometry;
  }

  /**
   * Generates a vertical smooth gradient CanvasTexture for Buddy's liquid-glass body.
   */
  function createGradientTexture(stops) {
    const canvas = document.createElement("canvas");
    canvas.width = 64;
    canvas.height = 512;
    const ctx = canvas.getContext("2d");
    const gradient = ctx.createLinearGradient(0, 0, 0, canvas.height);

    for (const [offset, color] of stops) {
      gradient.addColorStop(offset, color);
    }

    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, canvas.width, canvas.height);

    const texture = new THREE.CanvasTexture(canvas);
    if ("colorSpace" in texture && THREE.SRGBColorSpace) {
      texture.colorSpace = THREE.SRGBColorSpace;
    } else if ("encoding" in texture && THREE.sRGBEncoding !== undefined) {
      texture.encoding = THREE.sRGBEncoding;
    }
    texture.needsUpdate = true;
    return texture;
  }

  /**
   * Generates a soft radial contact shadow CanvasTexture.
   */
  function createContactShadowTexture(hexColor) {
    const size = 256;
    const canvas = document.createElement("canvas");
    canvas.width = size;
    canvas.height = size;
    const ctx = canvas.getContext("2d");

    const color = new THREE.Color(hexColor);
    const r = Math.round(color.r * 255);
    const g = Math.round(color.g * 255);
    const b = Math.round(color.b * 255);

    const grad = ctx.createRadialGradient(
      size / 2, size / 2, size * 0.04,
      size / 2, size / 2, size * 0.48
    );
    grad.addColorStop(0.0, `rgba(${r}, ${g}, ${b}, 0.82)`);
    grad.addColorStop(0.45, `rgba(${r}, ${g}, ${b}, 0.34)`);
    grad.addColorStop(1.0, `rgba(${r}, ${g}, ${b}, 0.0)`);

    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, size, size);

    const texture = new THREE.CanvasTexture(canvas);
    texture.needsUpdate = true;
    return texture;
  }

  /**
   * Creates a lightweight Fresnel rim ShaderMaterial for liquid-glass glow and cleaning shield.
   */
  function createFresnelMaterial(options) {
    return new THREE.ShaderMaterial({
      uniforms: {
        uColor: { value: new THREE.Color(options.color ?? 0x38bdf8) },
        uSecondaryColor: { value: new THREE.Color(options.secondaryColor ?? 0x2dd4bf) },
        uOpacity: { value: options.opacity ?? 0.35 },
        uPower: { value: options.power ?? 2.6 },
        uTime: { value: 0 },
        uPulse: { value: 0 },
      },
      vertexShader: [
        "varying vec3 vNormalWorld;",
        "varying vec3 vViewDir;",
        "varying vec3 vLocalPos;",
        "void main() {",
        "  vLocalPos = position;",
        "  vec4 worldPos = modelMatrix * vec4(position, 1.0);",
        "  vNormalWorld = normalize(mat3(modelMatrix) * normal);",
        "  vViewDir = normalize(cameraPosition - worldPos.xyz);",
        "  gl_Position = projectionMatrix * viewMatrix * worldPos;",
        "}",
      ].join("\n"),
      fragmentShader: [
        "uniform vec3 uColor;",
        "uniform vec3 uSecondaryColor;",
        "uniform float uOpacity;",
        "uniform float uPower;",
        "uniform float uTime;",
        "uniform float uPulse;",
        "varying vec3 vNormalWorld;",
        "varying vec3 vViewDir;",
        "varying vec3 vLocalPos;",
        "void main() {",
        "  float ndotv = clamp(dot(normalize(vNormalWorld), normalize(vViewDir)), 0.0, 1.0);",
        "  float fresnel = pow(1.0 - ndotv, uPower);",
        "  float blend = clamp(vLocalPos.y * 0.5 + 0.5, 0.0, 1.0);",
        "  vec3 col = mix(uSecondaryColor, uColor, blend);",
        "  float shimmer = 0.88 + 0.12 * sin(vLocalPos.y * 6.0 - uTime * 3.8);",
        "  float alpha = clamp((fresnel * shimmer + uPulse * 0.35 * (0.35 + fresnel)) * uOpacity, 0.0, 1.0);",
        "  gl_FragColor = vec4(col * (1.0 + uPulse * 0.5), alpha);",
        "}",
      ].join("\n"),
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      side: THREE.FrontSide,
    });
  }

  /**
   * ProceduralEnvFactory
   * Synthesizes a clean studio softbox environment map locally via PMREMGenerator
   * so glossy clearcoat and iridescent materials gleam without any external HDR files.
   */
  class ProceduralEnvFactory {
    static createStudioEnvironment(renderer) {
      const pmremGenerator = new THREE.PMREMGenerator(renderer);
      pmremGenerator.compileEquirectangularShader();

      const envScene = new THREE.Scene();
      envScene.background = new THREE.Color(0x0f172a);

      const panelGeo = new THREE.PlaneGeometry(1, 1);
      const panels = [
        // Overhead bright softbox
        { pos: [0, 7, 1], rot: [Math.PI / 2, 0, 0], scale: [12, 8, 1], color: 0xffffff },
        // Left sky-cyan studio strip
        { pos: [-8, 2, 2], rot: [0, Math.PI / 2, 0], scale: [9, 6, 1], color: 0x7dd3fc },
        // Right fresh-mint studio strip
        { pos: [8, 1.5, 2], rot: [0, -Math.PI / 2, 0], scale: [9, 6, 1], color: 0x5eead4 },
        // Front subtle specular catchlight strip
        { pos: [2.2, 3.2, 8], rot: [0, Math.PI, 0], scale: [4.5, 2.2, 1], color: 0xe0f2fe },
        // Warm bottom bounce for depth
        { pos: [0, -7, 0], rot: [-Math.PI / 2, 0, 0], scale: [10, 10, 1], color: 0x1e293b },
      ];

      const materials = [];
      for (const spec of panels) {
        const mat = new THREE.MeshBasicMaterial({ color: spec.color, side: THREE.DoubleSide });
        materials.push(mat);
        const mesh = new THREE.Mesh(panelGeo, mat);
        mesh.position.set(spec.pos[0], spec.pos[1], spec.pos[2]);
        mesh.rotation.set(spec.rot[0], spec.rot[1], spec.rot[2]);
        mesh.scale.set(spec.scale[0], spec.scale[1], spec.scale[2]);
        envScene.add(mesh);
      }

      const renderTarget = pmremGenerator.fromScene(envScene, 0.04);

      panelGeo.dispose();
      for (const mat of materials) {
        mat.dispose();
      }
      pmremGenerator.dispose();

      return renderTarget;
    }
  }

  /**
   * LightingRig
   * Manages studio key, fill, dual cyan/mint rim lights, hemisphere bounce,
   * and an animated aura point light tuned smoothly for Dark and Light macOS themes.
   */
  class LightingRig {
    constructor(scene, initialTheme = "dark") {
      this.group = new THREE.Group();
      this.theme = VALID_THEMES.has(initialTheme) ? initialTheme : "dark";
      this.state = "idle";
      this.pulseBoost = 0;

      const palette = THEME_PALETTES[this.theme];

      this.hemiLight = new THREE.HemisphereLight(
        palette.hemiSky,
        palette.hemiGround,
        palette.hemiIntensity
      );
      this.group.add(this.hemiLight);

      this.keyLight = new THREE.DirectionalLight(0xffffff, palette.keyIntensity);
      this.keyLight.position.set(2.8, 4.4, 4.8);
      this.group.add(this.keyLight);

      this.fillLight = new THREE.DirectionalLight(0xe0f2fe, palette.fillIntensity);
      this.fillLight.position.set(-3.4, 1.4, 3.6);
      this.group.add(this.fillLight);

      this.rimLightA = new THREE.PointLight(palette.rimColorA, palette.rimIntensityA, 12, 1.6);
      this.rimLightA.position.set(-2.5, 2.2, -1.8);
      this.group.add(this.rimLightA);

      this.rimLightB = new THREE.PointLight(palette.rimColorB, palette.rimIntensityB, 12, 1.6);
      this.rimLightB.position.set(2.6, -0.8, -1.5);
      this.group.add(this.rimLightB);

      this.auraLight = new THREE.PointLight(0x14b8a6, 0.2, 8, 1.8);
      this.auraLight.position.set(0, 0.2, 1.4);
      this.group.add(this.auraLight);

      this._targetRimA = new THREE.Color(palette.rimColorA);
      this._targetRimB = new THREE.Color(palette.rimColorB);
      this._targetAura = new THREE.Color(0x14b8a6);
      this._targetHemiSky = new THREE.Color(palette.hemiSky);
      this._targetHemiGround = new THREE.Color(palette.hemiGround);

      scene.add(this.group);
    }

    setTheme(themeName) {
      if (!VALID_THEMES.has(themeName)) return;
      this.theme = themeName;
      const palette = THEME_PALETTES[this.theme];
      this._targetRimA.setHex(palette.rimColorA);
      this._targetRimB.setHex(palette.rimColorB);
      this._targetHemiSky.setHex(palette.hemiSky);
      this._targetHemiGround.setHex(palette.hemiGround);
    }

    setState(stateName) {
      if (!VALID_STATES.has(stateName)) return;
      this.state = stateName;
      if (stateName === "celebrating") {
        this._targetAura.setHex(0xfbbf24);
      } else if (stateName === "cleaning") {
        this._targetAura.setHex(0x14b8a6);
      } else {
        this._targetAura.setHex(0x38bdf8);
      }
    }

    triggerPulse(amount = 1.0) {
      this.pulseBoost = Math.min(1.6, this.pulseBoost + amount);
    }

    update(dt, elapsed) {
      const palette = THEME_PALETTES[this.theme];
      const lerpRate = Math.min(1, dt * 6.5);

      this.pulseBoost = Math.max(0, this.pulseBoost - dt * 3.2);

      const cleaningBoost = this.state === "cleaning" ? 0.65 : 0;
      const celebratingBoost = this.state === "celebrating" ? 0.95 : 0;

      this.keyLight.intensity += (palette.keyIntensity - this.keyLight.intensity) * lerpRate;
      this.fillLight.intensity += (palette.fillIntensity - this.fillLight.intensity) * lerpRate;
      this.hemiLight.intensity += (palette.hemiIntensity - this.hemiLight.intensity) * lerpRate;
      this.hemiLight.color.lerp(this._targetHemiSky, lerpRate);
      this.hemiLight.groundColor.lerp(this._targetHemiGround, lerpRate);

      const targetRimAIntensity = palette.rimIntensityA + cleaningBoost * 1.1 + this.pulseBoost * 1.2;
      const targetRimBIntensity = palette.rimIntensityB + cleaningBoost * 1.0 + celebratingBoost * 0.8;
      this.rimLightA.intensity += (targetRimAIntensity - this.rimLightA.intensity) * lerpRate;
      this.rimLightB.intensity += (targetRimBIntensity - this.rimLightB.intensity) * lerpRate;
      this.rimLightA.color.lerp(this._targetRimA, lerpRate);
      this.rimLightB.color.lerp(this._targetRimB, lerpRate);

      // Gentle orbiting rim motion for living liquid-glass specular highlights
      this.rimLightA.position.x = -2.4 + Math.cos(elapsed * 0.7) * 0.45;
      this.rimLightA.position.y = 2.0 + Math.sin(elapsed * 0.9) * 0.35;
      this.rimLightB.position.x = 2.5 + Math.sin(elapsed * 0.65) * 0.45;
      this.rimLightB.position.y = -0.6 + Math.cos(elapsed * 0.8) * 0.35;

      const targetAuraIntensity =
        (this.state === "cleaning" ? 1.85 + Math.sin(elapsed * 4.5) * 0.35 : 0.25) +
        (this.state === "celebrating" ? 2.1 : 0) +
        this.pulseBoost * 1.4;
      this.auraLight.intensity += (targetAuraIntensity - this.auraLight.intensity) * lerpRate;
      this.auraLight.color.lerp(this._targetAura, lerpRate);
    }

    dispose() {
      this.group.clear();
    }
  }

  /**
   * BuddyCharacter
   * Adorable, glossy 3D liquid-glass / bubble-orb cleaning companion with:
   *  - Sculpted cushion-orb body with sky-cyan -> fresh-mint clearcoat iridescence
   *  - Expressive blinking vertical oval eyes with dual catchlights + happy-arc eyes
   *  - Soft glowing cheeks & expressive smile
   *  - Floating 4-point diamond sparkle halo crown
   *  - Protective iridescent shield bubble & orbiting sparkle rings for Cleaning mode
   *  - Spring squash-and-stretch physics for taps, blocked inputs, and celebration flips
   */
  class BuddyCharacter {
    constructor(scene, initialTheme = "dark") {
      this.root = new THREE.Group();
      this.bodyPivot = new THREE.Group();
      this.root.add(this.bodyPivot);

      this.theme = VALID_THEMES.has(initialTheme) ? initialTheme : "dark";
      this.state = "idle";

      this._geometries = [];
      this._materials = [];
      this._textures = {};

      // Pointer parallax targets (normalized -1..1)
      this.pointerTarget = { x: 0, y: 0 };
      this.pointerSmooth = { x: 0, y: 0 };

      // Spring-damper squash-and-stretch (tracks scaleY; X & Z preserve volume)
      this.squishPos = 1.0;
      this.squishVel = 0.0;

      // Tap spin & joyful hop state
      this.spinAngle = 0;
      this.spinVelocity = 0;
      this.hopOffset = 0;
      this.hopVelocity = 0;
      this.wiggleTimer = 0;
      this.wiggleDirection = 1;
      this.happyExpressionTimer = 0;

      // Celebration choreography timer
      this.celebrationTime = 0;
      this.flipAngleX = 0;

      // Cleaning shield blend (0 = idle, 1 = full active shield)
      this.cleaningMix = 0;
      this.shieldPulse = 0;

      // Natural blinking timer
      this.blinkTimer = 2.6;
      this.blinkProgress = 0;
      this.isBlinking = false;
      this.doubleBlinkQueued = false;

      this._buildTextures();
      this._buildBody();
      this._buildFace();
      this._buildSparkleHalo();
      this._buildCleaningAura();
      this._buildContactShadow();

      this.setTheme(this.theme);
      scene.add(this.root);
    }

    _trackGeo(geo) {
      this._geometries.push(geo);
      return geo;
    }

    _trackMat(mat) {
      this._materials.push(mat);
      return mat;
    }

    _buildTextures() {
      this._textures.bodyDark = createGradientTexture(THEME_PALETTES.dark.bodyGradientStops);
      this._textures.bodyLight = createGradientTexture(THEME_PALETTES.light.bodyGradientStops);
      this._textures.shadowDark = createContactShadowTexture(THEME_PALETTES.dark.shadowColor);
      this._textures.shadowLight = createContactShadowTexture(THEME_PALETTES.light.shadowColor);
    }

    _buildBody() {
      // Sculpt a plush, softly rounded liquid-glass cushion-orb
      const bodyGeo = this._trackGeo(new THREE.SphereGeometry(0.84, 64, 48));
      const posAttr = bodyGeo.attributes.position;
      const v = new THREE.Vector3();

      for (let i = 0; i < posAttr.count; i++) {
        v.fromBufferAttribute(posAttr, i);
        const ny = v.y / 0.84;
        // Slightly plump lower cheeks & friendly pillowy squircle-orb profile
        const cheekFullness = 1.0 + 0.06 * Math.exp(-Math.pow((ny + 0.14) * 2.1, 2));
        const crownSoftness = 1.0 - 0.03 * Math.max(0, ny);
        v.x *= 1.08 * cheekFullness * crownSoftness;
        v.y *= 0.95;
        v.z *= 0.98 * cheekFullness;
        posAttr.setXYZ(i, v.x, v.y, v.z);
      }
      bodyGeo.computeVertexNormals();

      const palette = THEME_PALETTES[this.theme];
      this.bodyMaterial = this._trackMat(
        new THREE.MeshPhysicalMaterial({
          map: this._textures.bodyDark,
          color: 0xffffff,
          emissive: new THREE.Color(palette.bodyEmissive),
          emissiveIntensity: palette.bodyEmissiveIntensity,
          roughness: 0.13,
          metalness: 0.04,
          clearcoat: 1.0,
          clearcoatRoughness: 0.05,
          iridescence: 0.65,
          iridescenceIOR: 1.36,
          iridescenceThicknessRange: [140, 420],
          sheen: 0.45,
          sheenRoughness: 0.35,
          sheenColor: new THREE.Color(palette.bodySheen),
          envMapIntensity: palette.bodyEnvIntensity,
        })
      );

      this.bodyMesh = new THREE.Mesh(bodyGeo, this.bodyMaterial);
      this.bodyMesh.name = "SparkleBuddyBody";
      this.bodyPivot.add(this.bodyMesh);

      // Soft iridescent Fresnel rim overlay hugging the body
      const rimGeo = this._trackGeo(bodyGeo.clone());
      this.bodyFresnelMat = this._trackMat(
        createFresnelMaterial({
          color: palette.fresnelColor,
          secondaryColor: 0x2dd4bf,
          opacity: palette.fresnelOpacity,
          power: 2.8,
        })
      );
      this.bodyFresnelMesh = new THREE.Mesh(rimGeo, this.bodyFresnelMat);
      this.bodyFresnelMesh.scale.setScalar(1.018);
      this.bodyPivot.add(this.bodyFresnelMesh);

      // Tiny glossy specular dewdrop highlight nub on top-left crown for extra cuteness
      const nubGeo = this._trackGeo(new THREE.SphereGeometry(0.11, 24, 18));
      this.crownNubMat = this._trackMat(
        new THREE.MeshPhysicalMaterial({
          color: 0xe0f2fe,
          emissive: 0x38bdf8,
          emissiveIntensity: 0.35,
          roughness: 0.05,
          metalness: 0.0,
          clearcoat: 1.0,
          transparent: true,
          opacity: 0.55,
        })
      );
      const dewHighlight = new THREE.Mesh(nubGeo, this.crownNubMat);
      dewHighlight.position.set(-0.34, 0.56, 0.52);
      dewHighlight.scale.set(1.25, 0.68, 0.52);
      dewHighlight.rotation.set(-0.4, -0.45, 0.55);
      this.bodyPivot.add(dewHighlight);
    }

    _buildFace() {
      this.faceGroup = new THREE.Group();
      this.bodyPivot.add(this.faceGroup);

      // Expressive vertical oval obsidian eyes (#0F172A) with crisp #FFFFFF catchlights
      const eyeGeo = this._trackGeo(new THREE.SphereGeometry(0.115, 24, 20));
      const eyeMat = this._trackMat(
        new THREE.MeshPhysicalMaterial({
          color: 0x0f172a,
          roughness: 0.08,
          metalness: 0.06,
          clearcoat: 1.0,
          clearcoatRoughness: 0.04,
        })
      );
      const catchGeoLarge = this._trackGeo(new THREE.SphereGeometry(0.039, 14, 12));
      const catchGeoSmall = this._trackGeo(new THREE.SphereGeometry(0.019, 12, 10));
      const catchMat = this._trackMat(new THREE.MeshBasicMaterial({ color: 0xffffff }));
      const catchMatSoft = this._trackMat(new THREE.MeshBasicMaterial({ color: 0xe0f2fe }));

      const happyArcGeo = this._trackGeo(new THREE.TorusGeometry(0.095, 0.026, 12, 24, Math.PI));

      this.eyeGroups = [];
      this.happyEyeMeshes = [];

      const eyeConfigs = [
        { x: -0.275, rotY: -0.24 },
        { x: 0.275, rotY: 0.24 },
      ];

      for (const cfg of eyeConfigs) {
        const anchor = new THREE.Group();
        anchor.position.set(cfg.x, 0.085, 0.835);
        anchor.rotation.y = cfg.rotY;

        const eyeHolder = new THREE.Group();
        const pupil = new THREE.Mesh(eyeGeo, eyeMat);
        pupil.scale.set(0.84, 1.32, 0.56);
        eyeHolder.add(pupil);

        const catch1 = new THREE.Mesh(catchGeoLarge, catchMat);
        catch1.position.set(0.032, 0.052, 0.056);
        eyeHolder.add(catch1);

        const catch2 = new THREE.Mesh(catchGeoSmall, catchMatSoft);
        catch2.position.set(-0.026, -0.048, 0.054);
        eyeHolder.add(catch2);

        anchor.add(eyeHolder);
        this.eyeGroups.push(eyeHolder);

        // Happy '^' eye arc shown during celebration / tap joy
        const happyArc = new THREE.Mesh(happyArcGeo, eyeMat);
        happyArc.position.set(0, -0.015, 0.03);
        happyArc.visible = false;
        anchor.add(happyArc);
        this.happyEyeMeshes.push(happyArc);

        this.faceGroup.add(anchor);
      }

      // Soft cheek glow (#7DD3FC / #5EEAD4)
      const cheekGeo = this._trackGeo(new THREE.SphereGeometry(0.125, 20, 16));
      this.cheekMaterial = this._trackMat(
        new THREE.MeshStandardMaterial({
          color: 0x7dd3fc,
          emissive: 0x5eead4,
          emissiveIntensity: 0.65,
          roughness: 0.5,
          transparent: true,
          opacity: 0.54,
        })
      );

      this.cheeks = [];
      for (const side of [-1, 1]) {
        const cheek = new THREE.Mesh(cheekGeo, this.cheekMaterial);
        cheek.position.set(side * 0.48, -0.095, 0.745);
        cheek.rotation.y = side * 0.48;
        cheek.scale.set(1.22, 0.72, 0.32);
        this.faceGroup.add(cheek);
        this.cheeks.push(cheek);
      }

      // Minimalist warm glossy smile
      const smileGeo = this._trackGeo(new THREE.TorusGeometry(0.115, 0.022, 12, 24, Math.PI * 0.74));
      this.smileMesh = new THREE.Mesh(smileGeo, eyeMat);
      this.smileMesh.position.set(0, -0.06, 0.875);
      this.smileMesh.rotation.z = Math.PI + Math.PI * 0.13;
      this.faceGroup.add(this.smileMesh);
    }

    _buildSparkleHalo() {
      this.haloGroup = new THREE.Group();
      this.haloGroup.position.set(0, 0.98, 0);
      this.bodyPivot.add(this.haloGroup);

      const starGeo = this._trackGeo(createFourPointStarGeometry(0.115, 0.036, 0.036));
      this.haloStars = [];

      const specs = [
        { angle: 0.2, radius: 0.62, y: 0.1, scale: 1.05, color: 0xe0f2fe },
        { angle: 2.1, radius: 0.72, y: 0.02, scale: 0.78, color: 0x38bdf8 },
        { angle: 3.9, radius: 0.64, y: 0.14, scale: 0.9, color: 0x2dd4bf },
        { angle: 5.2, radius: 0.78, y: -0.04, scale: 0.64, color: 0xe0f2fe },
      ];

      for (const spec of specs) {
        const mat = this._trackMat(
          new THREE.MeshPhysicalMaterial({
            color: spec.color,
            emissive: spec.color,
            emissiveIntensity: 0.55,
            roughness: 0.12,
            metalness: 0.25,
            clearcoat: 1.0,
          })
        );
        const mesh = new THREE.Mesh(starGeo, mat);
        mesh.scale.setScalar(spec.scale);
        this.haloGroup.add(mesh);
        this.haloStars.push({
          mesh,
          mat,
          baseColor: new THREE.Color(spec.color),
          goldColor: new THREE.Color(0xfbbf24),
          angle: spec.angle,
          radius: spec.radius,
          baseY: spec.y,
          baseScale: spec.scale,
          phase: spec.angle * 1.7,
        });
      }
    }

    _buildCleaningAura() {
      this.auraGroup = new THREE.Group();
      this.auraGroup.visible = false;
      this.bodyPivot.add(this.auraGroup);

      // Protective iridescent shield shell around Buddy
      const shieldGeo = this._trackGeo(new THREE.SphereGeometry(1.18, 48, 36));
      this.shieldMaterial = this._trackMat(
        createFresnelMaterial({
          color: 0x38bdf8,
          secondaryColor: 0x14b8a6,
          opacity: 0.0,
          power: 2.15,
        })
      );
      this.shieldMesh = new THREE.Mesh(shieldGeo, this.shieldMaterial);
      this.auraGroup.add(this.shieldMesh);

      // Two sleek angled orbiting energy/sparkle rings
      const ringGeoA = this._trackGeo(new THREE.TorusGeometry(1.14, 0.014, 12, 72));
      const ringGeoB = this._trackGeo(new THREE.TorusGeometry(1.28, 0.011, 12, 72));
      const orbStarGeo = this._trackGeo(createFourPointStarGeometry(0.085, 0.028, 0.026));

      this.ringMatA = this._trackMat(
        new THREE.MeshBasicMaterial({
          color: 0x38bdf8,
          transparent: true,
          opacity: 0,
          blending: THREE.AdditiveBlending,
          depthWrite: false,
        })
      );
      this.ringMatB = this._trackMat(
        new THREE.MeshBasicMaterial({
          color: 0x2dd4bf,
          transparent: true,
          opacity: 0,
          blending: THREE.AdditiveBlending,
          depthWrite: false,
        })
      );
      this.ringStarMat = this._trackMat(
        new THREE.MeshBasicMaterial({
          color: 0xe0f2fe,
          transparent: true,
          opacity: 0,
        })
      );

      this.ringPivotA = new THREE.Group();
      this.ringPivotA.rotation.set(1.18, 0.25, 0.35);
      this.ringPivotA.add(new THREE.Mesh(ringGeoA, this.ringMatA));
      for (let i = 0; i < 3; i++) {
        const theta = (i * Math.PI * 2) / 3;
        const s = new THREE.Mesh(orbStarGeo, this.ringStarMat);
        s.position.set(Math.cos(theta) * 1.14, Math.sin(theta) * 1.14, 0);
        this.ringPivotA.add(s);
      }
      this.auraGroup.add(this.ringPivotA);

      this.ringPivotB = new THREE.Group();
      this.ringPivotB.rotation.set(1.32, -0.45, -0.42);
      this.ringPivotB.add(new THREE.Mesh(ringGeoB, this.ringMatB));
      for (let i = 0; i < 3; i++) {
        const theta = (i * Math.PI * 2) / 3 + 0.5;
        const s = new THREE.Mesh(orbStarGeo, this.ringStarMat);
        s.position.set(Math.cos(theta) * 1.28, Math.sin(theta) * 1.28, 0);
        s.scale.setScalar(0.82);
        this.ringPivotB.add(s);
      }
      this.auraGroup.add(this.ringPivotB);
    }

    _buildContactShadow() {
      const shadowGeo = this._trackGeo(new THREE.PlaneGeometry(2.15, 2.15));
      this.shadowMaterial = this._trackMat(
        new THREE.MeshBasicMaterial({
          map: this._textures.shadowDark,
          transparent: true,
          opacity: THEME_PALETTES[this.theme].shadowOpacity,
          depthWrite: false,
        })
      );
      this.shadowMesh = new THREE.Mesh(shadowGeo, this.shadowMaterial);
      this.shadowMesh.rotation.x = -Math.PI / 2;
      this.shadowMesh.position.set(0, -1.04, 0);
      this.root.add(this.shadowMesh);
    }

    setTheme(themeName) {
      if (!VALID_THEMES.has(themeName)) return;
      this.theme = themeName;
      const palette = THEME_PALETTES[themeName];

      this.bodyMaterial.map = themeName === "dark" ? this._textures.bodyDark : this._textures.bodyLight;
      this.bodyMaterial.emissive.setHex(palette.bodyEmissive);
      this.bodyMaterial.emissiveIntensity = palette.bodyEmissiveIntensity;
      this.bodyMaterial.sheenColor.setHex(palette.bodySheen);
      this.bodyMaterial.envMapIntensity = palette.bodyEnvIntensity;
      this.bodyMaterial.needsUpdate = true;

      this.bodyFresnelMat.uniforms.uColor.value.setHex(palette.fresnelColor);
      this.bodyFresnelMat.uniforms.uOpacity.value = palette.fresnelOpacity;

      this.cheekMaterial.color.setHex(palette.cheekColor);
      this.cheekMaterial.emissive.setHex(palette.cheekEmissive);
      this.cheekMaterial.opacity = palette.cheekOpacity;

      this.shadowMaterial.map = themeName === "dark" ? this._textures.shadowDark : this._textures.shadowLight;
      this.shadowMaterial.opacity = palette.shadowOpacity;
      this.shadowMaterial.needsUpdate = true;
    }

    setState(stateName) {
      if (!VALID_STATES.has(stateName)) return;
      const prev = this.state;
      this.state = stateName;

      if (stateName === "cleaning" && prev !== "cleaning") {
        // Energetic pop-in squish when entering active cleaning
        this.squishVel -= 3.6;
        this.shieldPulse = 1.0;
      } else if (stateName === "celebrating") {
        this.celebrationTime = 0;
        this.squishVel += 4.2;
        this.hopVelocity = 2.6;
        this.happyExpressionTimer = 2.6;
      } else if (stateName === "idle" && prev !== "idle") {
        // Calm settling breath
        this.squishVel -= 1.2;
      }
    }

    setPointer(nx, ny) {
      this.pointerTarget.x = Math.max(-1, Math.min(1, nx));
      this.pointerTarget.y = Math.max(-1, Math.min(1, ny));
    }

    triggerTapReaction() {
      this.spinVelocity = Math.PI * 3.8;
      this.squishVel -= 4.4;
      this.hopVelocity = 1.75;
      this.happyExpressionTimer = Math.max(this.happyExpressionTimer, 0.95);
    }

    triggerBlockedInput(kind) {
      this.shieldPulse = 1.15;
      if (kind === "pointer") {
        this.squishVel -= 4.8;
        this.hopVelocity = Math.max(this.hopVelocity, 1.35);
        this.wiggleDirection = -this.wiggleDirection;
        this.wiggleTimer = 0.42;
      } else {
        // "keyboard": crisp energetic bounce + quick playful shimmy
        this.squishVel -= 5.2;
        this.hopVelocity = Math.max(this.hopVelocity, 1.05);
        this.wiggleDirection = Math.random() > 0.5 ? 1 : -1;
        this.wiggleTimer = 0.36;
      }
    }

    getWorldCenter(target = new THREE.Vector3()) {
      return this.bodyPivot.getWorldPosition(target);
    }

    getHitTargets() {
      return [this.bodyMesh];
    }

    _updateBlinking(dt) {
      if (this.happyExpressionTimer > 0) {
        this.happyExpressionTimer = Math.max(0, this.happyExpressionTimer - dt);
      }

      const showHappyEyes = this.happyExpressionTimer > 0 || (this.state === "celebrating" && this.celebrationTime < 2.8);
      for (let i = 0; i < this.eyeGroups.length; i++) {
        this.eyeGroups[i].visible = !showHappyEyes;
        this.happyEyeMeshes[i].visible = showHappyEyes;
      }

      if (showHappyEyes) return;

      if (!this.isBlinking) {
        this.blinkTimer -= dt;
        if (this.blinkTimer <= 0) {
          this.isBlinking = true;
          this.blinkProgress = 0;
          this.doubleBlinkQueued = Math.random() < 0.24;
        }
      } else {
        this.blinkProgress += dt * 7.8;
        if (this.blinkProgress >= Math.PI) {
          this.isBlinking = false;
          for (const eye of this.eyeGroups) {
            eye.scale.y = 1;
          }
          if (this.doubleBlinkQueued) {
            this.doubleBlinkQueued = false;
            this.blinkTimer = 0.14;
          } else {
            this.blinkTimer = 2.6 + Math.random() * 3.0;
          }
        } else {
          const squash = Math.max(0.08, 1.0 - Math.sin(this.blinkProgress) * 0.92);
          for (const eye of this.eyeGroups) {
            eye.scale.y = squash;
          }
        }
      }
    }

    update(dt, elapsed) {
      // Smooth pointer parallax
      const pointerRate = Math.min(1, dt * 7.5);
      this.pointerSmooth.x += (this.pointerTarget.x - this.pointerSmooth.x) * pointerRate;
      this.pointerSmooth.y += (this.pointerTarget.y - this.pointerSmooth.y) * pointerRate;

      // Spring-damper squash & stretch
      const stiffness = 175.0;
      const damping = 12.5;
      const force = (1.0 - this.squishPos) * stiffness - this.squishVel * damping;
      this.squishVel += force * dt;
      this.squishPos = Math.max(0.68, Math.min(1.36, this.squishPos + this.squishVel * dt));

      // Volume-preserving squash/stretch + subtle breathing
      const breath = 1.0 + Math.sin(elapsed * 2.2) * 0.018;
      const sy = this.squishPos * breath;
      const sxz = 1.0 / Math.sqrt(Math.max(0.5, sy));
      this.bodyMesh.scale.set(sxz, sy, sxz);
      this.bodyFresnelMesh.scale.set(sxz * 1.018, sy * 1.018, sxz * 1.018);

      // Hop physics
      if (this.hopOffset > 0 || this.hopVelocity !== 0) {
        this.hopVelocity -= 9.8 * dt;
        this.hopOffset += this.hopVelocity * dt;
        if (this.hopOffset <= 0) {
          this.hopOffset = 0;
          if (Math.abs(this.hopVelocity) > 0.6) {
            this.squishVel -= Math.abs(this.hopVelocity) * 1.3;
          }
          this.hopVelocity = 0;
        }
      }

      // Tap spin decay
      if (Math.abs(this.spinVelocity) > 0.01 || Math.abs(this.spinAngle) > 0.005) {
        this.spinAngle += this.spinVelocity * dt;
        this.spinVelocity *= Math.exp(-5.2 * dt);
        if (Math.abs(this.spinVelocity) < 0.2) {
          // Smoothly unwind spinAngle to nearest full turn (0 mod 2pi)
          const nearestTurn = Math.round(this.spinAngle / (Math.PI * 2)) * Math.PI * 2;
          this.spinAngle += (nearestTurn - this.spinAngle) * Math.min(1, dt * 8.0);
          if (Math.abs(nearestTurn - this.spinAngle) < 0.004) {
            this.spinAngle = 0;
            this.spinVelocity = 0;
          }
        }
      }

      // Blocked-input wiggle decay
      let wiggleZ = 0;
      if (this.wiggleTimer > 0) {
        this.wiggleTimer = Math.max(0, this.wiggleTimer - dt);
        wiggleZ = Math.sin(this.wiggleTimer * 36.0) * 0.16 * (this.wiggleTimer / 0.42) * this.wiggleDirection;
      }

      // State-specific base choreography
      let targetX = 0;
      let targetY = Math.sin(elapsed * 2.1) * 0.095 + 0.04;
      let targetRotZ = -this.pointerSmooth.x * 0.11;
      let targetRotX = -this.pointerSmooth.y * 0.22;
      let targetRotY = this.pointerSmooth.x * 0.36;

      if (this.state === "cleaning") {
        // Playful rhythmic wiping / buffing figure-8 glide
        const sweep = elapsed * 2.75;
        targetX = Math.sin(sweep) * 0.34;
        targetY = Math.sin(sweep * 2.0) * 0.075 + 0.08;
        targetRotZ = -Math.cos(sweep) * 0.16 - this.pointerSmooth.x * 0.05;
        targetRotY = Math.sin(sweep) * 0.24 + this.pointerSmooth.x * 0.18;
        targetRotX = -0.05 - this.pointerSmooth.y * 0.12;
      } else if (this.state === "celebrating") {
        this.celebrationTime += dt;
        // Joyful hop + smooth 360 celebratory spin in first 1.2s, then settle gently
        const t = this.celebrationTime;
        if (t < 1.15) {
          const p = t / 1.15;
          const ease = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
          targetRotY = ease * Math.PI * 2;
          targetY = Math.sin(p * Math.PI) * 0.44 + 0.08;
          targetRotZ = Math.sin(p * Math.PI * 2) * 0.14;
        } else {
          // Gentle joyful bobbing as sparkles settle back into calm idle
          const calm = Math.min(1, (t - 1.15) / 1.8);
          const excite = 1.0 - calm * 0.72;
          targetY = Math.sin(elapsed * (2.1 + excite * 2.6)) * (0.095 + excite * 0.075) + 0.05;
          targetRotZ = Math.sin(elapsed * 4.5) * 0.08 * excite - this.pointerSmooth.x * 0.1;
        }
      }

      const posLerp = Math.min(1, dt * 8.5);
      this.bodyPivot.position.x += (targetX - this.bodyPivot.position.x) * posLerp;
      this.bodyPivot.position.y += (targetY + this.hopOffset - this.bodyPivot.position.y) * posLerp;

      this.bodyPivot.rotation.x += (targetRotX - this.bodyPivot.rotation.x) * posLerp;
      this.bodyPivot.rotation.y += (targetRotY + this.spinAngle - this.bodyPivot.rotation.y) * posLerp;
      this.bodyPivot.rotation.z += (targetRotZ + wiggleZ - this.bodyPivot.rotation.z) * posLerp;

      // Subtle face reaction to state
      const targetSmileScale = this.state === "celebrating" || this.happyExpressionTimer > 0 ? 1.24 : 1.0;
      this.smileMesh.scale.x += (targetSmileScale - this.smileMesh.scale.x) * Math.min(1, dt * 10);
      this.smileMesh.scale.y += (targetSmileScale - this.smileMesh.scale.y) * Math.min(1, dt * 10);

      // Update blinking & expressions
      this._updateBlinking(dt);

      // Update Fresnel time & shield pulse
      this.bodyFresnelMat.uniforms.uTime.value = elapsed;
      this.shieldPulse = Math.max(0, this.shieldPulse - dt * 2.8);
      this.bodyFresnelMat.uniforms.uPulse.value = this.shieldPulse * 0.65;

      // Update floating sparkle halo
      const haloSpeed = this.state === "cleaning" ? 1.65 : this.state === "celebrating" ? 2.1 : 0.68;
      this.haloGroup.rotation.y += dt * haloSpeed;
      const goldBlend = this.state === "celebrating" ? 1.0 : 0.0;

      for (const star of this.haloStars) {
        const bob = Math.sin(elapsed * 2.6 + star.phase) * 0.055;
        const twinkle = 0.86 + Math.sin(elapsed * 4.2 + star.phase) * 0.18;
        star.mesh.position.set(
          Math.cos(star.angle) * star.radius,
          star.baseY + bob,
          Math.sin(star.angle) * star.radius
        );
        star.mesh.rotation.y = elapsed * 1.8 + star.phase;
        star.mesh.rotation.z = Math.sin(elapsed * 1.4 + star.phase) * 0.25;
        star.mesh.scale.setScalar(star.baseScale * twinkle);

        const targetCol = goldBlend > 0.5 && star.phase > 3.0 ? star.goldColor : star.baseColor;
        star.mat.color.lerp(targetCol, Math.min(1, dt * 5));
        star.mat.emissive.lerp(targetCol, Math.min(1, dt * 5));
      }

      // Smoothly blend Cleaning Mode shield & orbiting rings
      const targetCleanMix = this.state === "cleaning" ? 1.0 : 0.0;
      this.cleaningMix += (targetCleanMix - this.cleaningMix) * Math.min(1, dt * 6.0);

      if (this.cleaningMix > 0.01) {
        this.auraGroup.visible = true;
        const scale = 0.78 + this.cleaningMix * 0.22 + this.shieldPulse * 0.06;
        this.auraGroup.scale.setScalar(scale);

        this.shieldMaterial.uniforms.uTime.value = elapsed;
        this.shieldMaterial.uniforms.uOpacity.value = this.cleaningMix * (this.theme === "dark" ? 0.56 : 0.44);
        this.shieldMaterial.uniforms.uPulse.value = this.shieldPulse;

        this.ringMatA.opacity = this.cleaningMix * (0.58 + this.shieldPulse * 0.35);
        this.ringMatB.opacity = this.cleaningMix * (0.48 + this.shieldPulse * 0.35);
        this.ringStarMat.opacity = this.cleaningMix * 0.95;

        this.ringPivotA.rotation.z += dt * (1.85 + this.shieldPulse * 2.2);
        this.ringPivotB.rotation.z -= dt * (1.45 + this.shieldPulse * 1.8);
      } else {
        this.auraGroup.visible = false;
      }

      // Ground contact shadow tracks Buddy's X and scales subtly with elevation
      const elevation = Math.max(0, this.bodyPivot.position.y + 0.04);
      const shadowScale = Math.max(0.62, 1.0 - elevation * 0.42);
      this.shadowMesh.position.x = this.bodyPivot.position.x;
      this.shadowMesh.scale.set(shadowScale, shadowScale, 1);
      const baseShadowOpacity = THEME_PALETTES[this.theme].shadowOpacity;
      this.shadowMaterial.opacity = baseShadowOpacity * shadowScale;
    }

    dispose() {
      for (const geo of this._geometries) {
        geo.dispose();
      }
      for (const mat of this._materials) {
        mat.dispose();
      }
      for (const key of Object.keys(this._textures)) {
        this._textures[key].dispose();
      }
      this.root.clear();
    }
  }

  /**
   * BubbleSystem
   * Renders lazily rising translucent iridescent soap bubbles around Buddy
   * plus bursts of iridescent mini-bubbles on blocked inputs, taps, and celebrations.
   */
  class BubbleSystem {
    constructor(scene, initialTheme = "dark") {
      this.group = new THREE.Group();
      this.theme = VALID_THEMES.has(initialTheme) ? initialTheme : "dark";
      this.state = "idle";

      this.sharedGeo = new THREE.SphereGeometry(1, 20, 16);
      this.ambientBubbles = [];
      this.burstBubbles = [];
      this._materials = [];

      const palette = THEME_PALETTES[this.theme];
      this.ambientMat = this._createBubbleMaterial(palette.bubbleTint, palette.bubbleOpacity);

      // Seed ambient lazily-rising soap bubbles
      const ambientCount = 15;
      for (let i = 0; i < ambientCount; i++) {
        const mesh = new THREE.Mesh(this.sharedGeo, this.ambientMat);
        const bubble = {
          mesh,
          baseX: 0,
          baseZ: 0,
          y: -1.5 + Math.random() * 3.0,
          radius: 0.045 + Math.random() * 0.09,
          speedY: 0.16 + Math.random() * 0.22,
          swayAmp: 0.08 + Math.random() * 0.14,
          swayFreq: 0.9 + Math.random() * 1.1,
          phase: Math.random() * Math.PI * 2,
        };
        this._resetAmbientHorizontal(bubble);
        mesh.position.set(bubble.baseX, bubble.y, bubble.baseZ);
        mesh.scale.setScalar(bubble.radius);
        this.group.add(mesh);
        this.ambientBubbles.push(bubble);
      }

      // Pool dynamic burst mini-bubbles to avoid per-event GC churn
      const burstPoolSize = 44;
      for (let i = 0; i < burstPoolSize; i++) {
        const mat = this._createBubbleMaterial(palette.bubbleTint, palette.bubbleOpacity * 1.35);
        const mesh = new THREE.Mesh(this.sharedGeo, mat);
        mesh.visible = false;
        this.group.add(mesh);
        this.burstBubbles.push({
          mesh,
          mat,
          active: false,
          age: 0,
          life: 1,
          radius: 0.06,
          vx: 0,
          vy: 0,
          vz: 0,
        });
      }

      scene.add(this.group);
    }

    _createBubbleMaterial(tintHex, opacity) {
      const mat = new THREE.MeshPhysicalMaterial({
        color: tintHex,
        emissive: 0x38bdf8,
        emissiveIntensity: 0.14,
        roughness: 0.04,
        metalness: 0.02,
        clearcoat: 1.0,
        clearcoatRoughness: 0.02,
        iridescence: 1.0,
        iridescenceIOR: 1.33,
        iridescenceThicknessRange: [180, 520],
        transparent: true,
        opacity,
        depthWrite: false,
      });
      this._materials.push(mat);
      return mat;
    }

    _resetAmbientHorizontal(bubble) {
      // Keep bubbles framing Buddy rather than blocking the face directly
      const side = Math.random() > 0.5 ? 1 : -1;
      bubble.baseX = side * (0.75 + Math.random() * 1.45);
      bubble.baseZ = -0.9 + Math.random() * 1.5;
    }

    setTheme(themeName) {
      if (!VALID_THEMES.has(themeName)) return;
      this.theme = themeName;
      const palette = THEME_PALETTES[themeName];
      this.ambientMat.color.setHex(palette.bubbleTint);
      this.ambientMat.opacity = palette.bubbleOpacity;
      for (const b of this.burstBubbles) {
        b.mat.color.setHex(palette.bubbleTint);
      }
    }

    setState(stateName) {
      if (!VALID_STATES.has(stateName)) return;
      this.state = stateName;
    }

    emitBurst(origin, count = 12, speedScale = 1.0) {
      let spawned = 0;
      for (const b of this.burstBubbles) {
        if (b.active) continue;
        const theta = Math.random() * Math.PI * 2;
        const phi = (Math.random() - 0.35) * Math.PI * 0.7;
        const speed = (1.1 + Math.random() * 1.65) * speedScale;

        b.active = true;
        b.age = 0;
        b.life = 0.75 + Math.random() * 0.65;
        b.radius = 0.042 + Math.random() * 0.075;
        b.vx = Math.cos(theta) * Math.cos(phi) * speed;
        b.vy = Math.sin(phi) * speed + 0.65;
        b.vz = Math.sin(theta) * Math.cos(phi) * speed * 0.65;

        b.mesh.position.set(
          origin.x + Math.cos(theta) * 0.38,
          origin.y + (Math.random() - 0.5) * 0.32,
          origin.z + 0.15
        );
        b.mesh.scale.setScalar(0.001);
        b.mesh.visible = true;

        spawned++;
        if (spawned >= count) break;
      }
    }

    update(dt, elapsed) {
      const speedMult = this.state === "cleaning" ? 1.55 : this.state === "celebrating" ? 1.35 : 1.0;

      for (const b of this.ambientBubbles) {
        b.y += b.speedY * speedMult * dt;
        if (b.y > 1.75) {
          b.y = -1.55;
          this._resetAmbientHorizontal(b);
        }

        const sway = Math.sin(elapsed * b.swayFreq + b.phase) * b.swayAmp;
        b.mesh.position.set(b.baseX + sway, b.y, b.baseZ);

        // Smooth fade-in at bottom and fade-out at top via scale envelope
        const bottomFade = Math.min(1, Math.max(0, (b.y + 1.55) / 0.45));
        const topFade = Math.min(1, Math.max(0, (1.75 - b.y) / 0.45));
        const wobble = 1.0 + Math.sin(elapsed * 3.1 + b.phase) * 0.06;
        const r = b.radius * bottomFade * topFade;
        b.mesh.scale.set(r * wobble, r / wobble, r);
      }

      const baseOpacity = THEME_PALETTES[this.theme].bubbleOpacity * 1.45;
      for (const b of this.burstBubbles) {
        if (!b.active) continue;
        b.age += dt;
        const t = b.age / b.life;
        if (t >= 1) {
          b.active = false;
          b.mesh.visible = false;
          continue;
        }

        // Air drag + gentle soap-bubble buoyancy
        const drag = Math.exp(-2.4 * dt);
        b.vx *= drag;
        b.vy = b.vy * drag + 0.65 * dt;
        b.vz *= drag;

        b.mesh.position.x += b.vx * dt;
        b.mesh.position.y += b.vy * dt;
        b.mesh.position.z += b.vz * dt;

        const popIn = Math.min(1, t / 0.14);
        const fadeOut = 1.0 - Math.pow(t, 2.2);
        const s = b.radius * popIn * (0.65 + 0.35 * fadeOut);
        b.mesh.scale.setScalar(Math.max(0.001, s));
        b.mat.opacity = baseOpacity * fadeOut;
      }
    }

    dispose() {
      this.sharedGeo.dispose();
      for (const mat of this._materials) {
        mat.dispose();
      }
      this.group.clear();
    }
  }

  /**
   * SparkleBurstSystem
   * Launches glossy 3D 4-point diamond stars for celebration showers, taps, and blocked-input pops.
   */
  class SparkleBurstSystem {
    constructor(scene) {
      this.group = new THREE.Group();
      this.starGeo = createFourPointStarGeometry(0.11, 0.034, 0.032);
      this.particles = [];
      this._materials = [];

      const poolSize = 64;
      for (let i = 0; i < poolSize; i++) {
        const mat = new THREE.MeshPhysicalMaterial({
          color: 0x38bdf8,
          emissive: 0x38bdf8,
          emissiveIntensity: 0.7,
          roughness: 0.1,
          metalness: 0.35,
          clearcoat: 1.0,
          transparent: true,
          opacity: 1,
        });
        this._materials.push(mat);

        const mesh = new THREE.Mesh(this.starGeo, mat);
        mesh.visible = false;
        this.group.add(mesh);

        this.particles.push({
          mesh,
          mat,
          active: false,
          age: 0,
          life: 1,
          baseScale: 1,
          vx: 0,
          vy: 0,
          vz: 0,
          gravity: 2.2,
          spinX: 0,
          spinY: 0,
          spinZ: 0,
          twinklePhase: Math.random() * Math.PI * 2,
        });
      }

      scene.add(this.group);
    }

    emitMicroSparkles(origin, count = 10, paletteKey = "idle") {
      const palette = SPARKLE_COLORS[paletteKey] || SPARKLE_COLORS.idle;
      let spawned = 0;

      for (const p of this.particles) {
        if (p.active) continue;
        const angle = Math.random() * Math.PI * 2;
        const elev = (Math.random() - 0.25) * Math.PI * 0.7;
        const speed = 1.4 + Math.random() * 1.9;
        const colorHex = palette[Math.floor(Math.random() * palette.length)];

        p.active = true;
        p.age = 0;
        p.life = 0.65 + Math.random() * 0.55;
        p.baseScale = 0.55 + Math.random() * 0.65;
        p.vx = Math.cos(angle) * Math.cos(elev) * speed;
        p.vy = Math.sin(elev) * speed + 0.55;
        p.vz = Math.sin(angle) * Math.cos(elev) * speed * 0.55;
        p.gravity = 1.8;
        p.spinX = (Math.random() - 0.5) * 8;
        p.spinY = (Math.random() - 0.5) * 9;
        p.spinZ = (Math.random() - 0.5) * 7;

        p.mat.color.setHex(colorHex);
        p.mat.emissive.setHex(colorHex);
        p.mat.opacity = 1;

        p.mesh.position.set(
          origin.x + (Math.random() - 0.5) * 0.35,
          origin.y + (Math.random() - 0.5) * 0.35,
          origin.z + 0.22
        );
        p.mesh.visible = true;

        spawned++;
        if (spawned >= count) break;
      }
    }

    launchCelebrationShower(origin) {
      const palette = SPARKLE_COLORS.celebrating;
      let spawned = 0;
      const targetCount = 46;

      for (const p of this.particles) {
        if (p.active) continue;
        const angle = Math.random() * Math.PI * 2;
        const spread = 0.7 + Math.random() * 1.9;
        const colorHex = palette[Math.floor(Math.random() * palette.length)];

        p.active = true;
        p.age = 0;
        p.life = 1.55 + Math.random() * 1.25;
        p.baseScale = 0.62 + Math.random() * 0.92;
        p.vx = Math.cos(angle) * spread;
        p.vy = 2.0 + Math.random() * 2.35;
        p.vz = Math.sin(angle) * spread * 0.55;
        p.gravity = 2.45;
        p.spinX = (Math.random() - 0.5) * 9;
        p.spinY = (Math.random() - 0.5) * 11;
        p.spinZ = (Math.random() - 0.5) * 8;

        p.mat.color.setHex(colorHex);
        p.mat.emissive.setHex(colorHex);
        p.mat.opacity = 1;

        p.mesh.position.set(
          origin.x + (Math.random() - 0.5) * 0.4,
          origin.y + 0.1 + (Math.random() - 0.5) * 0.25,
          origin.z + 0.2
        );
        p.mesh.visible = true;

        spawned++;
        if (spawned >= targetCount) break;
      }
    }

    update(dt, elapsed) {
      for (const p of this.particles) {
        if (!p.active) continue;
        p.age += dt;
        const t = p.age / p.life;
        if (t >= 1) {
          p.active = false;
          p.mesh.visible = false;
          continue;
        }

        const drag = Math.exp(-1.55 * dt);
        p.vx *= drag;
        p.vz *= drag;
        p.vy = p.vy * Math.exp(-0.7 * dt) - p.gravity * dt;

        p.mesh.position.x += p.vx * dt;
        p.mesh.position.y += p.vy * dt;
        p.mesh.position.z += p.vz * dt;

        p.mesh.rotation.x += p.spinX * dt;
        p.mesh.rotation.y += p.spinY * dt;
        p.mesh.rotation.z += p.spinZ * dt;

        const popIn = Math.min(1, t / 0.1);
        const fadeOut = 1.0 - Math.pow(Math.max(0, (t - 0.45) / 0.55), 1.8);
        const twinkle = 0.8 + Math.sin(elapsed * 12.0 + p.twinklePhase) * 0.22;
        const s = Math.max(0.001, p.baseScale * popIn * fadeOut * twinkle);
        p.mesh.scale.setScalar(s);
        p.mat.opacity = fadeOut;
      }
    }

    dispose() {
      this.starGeo.dispose();
      for (const mat of this._materials) {
        mat.dispose();
      }
      this.group.clear();
    }
  }

  /**
   * CleaningStageApp
   * Main OOP Three.js stage controller managing transparent WebGLRenderer,
   * responsive ResizeObserver camera framing, HiDPI capping, pointer/tap raycasting,
   * Swift WKScriptMessageHandler dispatch, and lifecycle disposal.
   */
  class CleaningStageApp {
    constructor(canvas, options = {}) {
      if (!canvas) {
        throw new Error("CleaningStageApp requires a valid HTMLCanvasElement.");
      }

      this.canvas = canvas;
      this.container = canvas.parentElement || document.body;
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
      this._raycaster = new THREE.Raycaster();
      this._pointerNDC = new THREE.Vector2();
      this._tempCenter = new THREE.Vector3();
      this._celebrationSecondWaveTimer = null;

      this._initRenderer();
      this._initScene();
      this._bindEvents();
      this._handleResize();

      this._lastTimestamp = performance.now();
      this._rafId = window.requestAnimationFrame(this._boundAnimate);
    }

    _initRenderer() {
      this.renderer = new THREE.WebGLRenderer({
        canvas: this.canvas,
        alpha: true,
        antialias: true,
        powerPreference: "high-performance",
        premultipliedAlpha: true,
      });

      this.renderer.setClearColor(0x000000, 0);
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
      if ("outputColorSpace" in this.renderer && THREE.SRGBColorSpace) {
        this.renderer.outputColorSpace = THREE.SRGBColorSpace;
      } else if ("outputEncoding" in this.renderer && THREE.sRGBEncoding !== undefined) {
        this.renderer.outputEncoding = THREE.sRGBEncoding;
      }
      if ("physicallyCorrectLights" in this.renderer) {
        this.renderer.physicallyCorrectLights = true;
      }
      this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
      this.renderer.toneMappingExposure = THEME_PALETTES[this.theme].exposure;
    }

    _initScene() {
      this.scene = new THREE.Scene();

      // Offline studio reflection map for liquid-glass & iridescent clearcoat sheen
      this._envRenderTarget = ProceduralEnvFactory.createStudioEnvironment(this.renderer);
      this.scene.environment = this._envRenderTarget.texture;

      this.camera = new THREE.PerspectiveCamera(34, 1, 0.1, 40);
      this.camera.position.set(0, 0.24, 5.15);
      this.camera.lookAt(0, 0.08, 0);

      this.lighting = new LightingRig(this.scene, this.theme);
      this.buddy = new BuddyCharacter(this.scene, this.theme);
      this.bubbles = new BubbleSystem(this.scene, this.theme);
      this.sparkles = new SparkleBurstSystem(this.scene);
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
      this.canvas.addEventListener("pointermove", this._boundPointerMove, { passive: true });
      this.canvas.addEventListener("pointerleave", this._boundPointerLeave, { passive: true });
      this.canvas.addEventListener("pointerdown", this._boundPointerDown);
    }

    _handleResize() {
      if (this._isDisposed) return;
      const rect = this.container.getBoundingClientRect();
      const width = Math.max(1, Math.floor(rect.width || window.innerWidth || 400));
      const height = Math.max(1, Math.floor(rect.height || window.innerHeight || 210));
      const aspect = width / height;

      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
      this.renderer.setSize(width, height, false);

      this.camera.aspect = aspect;
      // Keep Buddy comfortably framed across both wide hero strips and square panes
      const baseZ = 5.15;
      const narrowPullback = aspect < 1.25 ? 1.25 / Math.max(0.65, aspect) : 1.0;
      this.camera.position.set(0, 0.24, baseZ * Math.min(1.55, narrowPullback));
      this.camera.lookAt(0, 0.08, 0);
      this.camera.updateProjectionMatrix();
      if (this.scene && this.renderer) {
        this.renderer.render(this.scene, this.camera);
      }
    }

    _updatePointerNDC(event) {
      const rect = this.canvas.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return false;
      const nx = ((event.clientX - rect.left) / rect.width) * 2 - 1;
      const ny = -(((event.clientY - rect.top) / rect.height) * 2 - 1);
      this._pointerNDC.set(nx, ny);
      return true;
    }

    _isPointerOnBuddy() {
      this._raycaster.setFromCamera(this._pointerNDC, this.camera);
      const hits = this._raycaster.intersectObjects(this.buddy.getHitTargets(), false);
      return hits.length > 0;
    }

    _handlePointerMove(event) {
      if (this._isDisposed) return;
      if (!this._updatePointerNDC(event)) return;
      this.buddy.setPointer(this._pointerNDC.x, this._pointerNDC.y);

      const hoveringBuddy = this._isPointerOnBuddy();
      this.canvas.classList.toggle("interactive-hover", hoveringBuddy);
    }

    _handlePointerLeave() {
      if (this._isDisposed) return;
      this.buddy.setPointer(0, 0);
      this.canvas.classList.remove("interactive-hover");
    }

    _handlePointerDown(event) {
      if (this._isDisposed) return;
      if (!this._updatePointerNDC(event)) return;

      // Hit Buddy directly OR within a forgiving central tap radius
      const hitBuddy = this._isPointerOnBuddy() || this._pointerNDC.length() < 0.58;
      if (!hitBuddy) return;

      this.buddy.triggerTapReaction();
      this.lighting.triggerPulse(0.75);

      const center = this.buddy.getWorldCenter(this._tempCenter);
      this.bubbles.emitBurst(center, 9, 0.9);
      this.sparkles.emitMicroSparkles(center, 12, this.state === "celebrating" ? "celebrating" : "idle");

      if (this.onBuddyTapped) {
        this.onBuddyTapped();
      }
    }

    setState(stateName) {
      if (this._isDisposed || !VALID_STATES.has(stateName)) return;
      this.state = stateName;

      if (this._celebrationSecondWaveTimer !== null) {
        window.clearTimeout(this._celebrationSecondWaveTimer);
        this._celebrationSecondWaveTimer = null;
      }

      this.lighting.setState(stateName);
      this.buddy.setState(stateName);
      this.bubbles.setState(stateName);

      const center = this.buddy.getWorldCenter(this._tempCenter);
      if (stateName === "cleaning") {
        this.lighting.triggerPulse(0.9);
        this.sparkles.emitMicroSparkles(center, 14, "cleaning");
        this.bubbles.emitBurst(center, 10, 0.95);
      } else if (stateName === "celebrating") {
        this.lighting.triggerPulse(1.25);
        this.sparkles.launchCelebrationShower(center);
        this.bubbles.emitBurst(center, 18, 1.25);

        // Secondary gentle sparkle cascade for a lush, joyful finish
        this._celebrationSecondWaveTimer = window.setTimeout(() => {
          if (this._isDisposed || this.state !== "celebrating") return;
          const pos = this.buddy.getWorldCenter(this._tempCenter);
          this.sparkles.emitMicroSparkles(pos, 18, "celebrating");
          this.bubbles.emitBurst(pos, 10, 0.95);
        }, 480);
      }
    }

    triggerBlockedInput(kind = "keyboard") {
      if (this._isDisposed) return;
      const normalized = kind === "pointer" ? "pointer" : "keyboard";
      const center = this.buddy.getWorldCenter(this._tempCenter);

      this.buddy.triggerBlockedInput(normalized);
      this.lighting.triggerPulse(0.95);
      this.bubbles.emitBurst(center, normalized === "pointer" ? 13 : 11, 1.15);
      this.sparkles.emitMicroSparkles(center, 10, "cleaning");
    }

    setTheme(themeName) {
      if (this._isDisposed || !VALID_THEMES.has(themeName)) return;
      this.theme = themeName;
      this.renderer.toneMappingExposure = THEME_PALETTES[themeName].exposure;
      this.lighting.setTheme(themeName);
      this.buddy.setTheme(themeName);
      this.bubbles.setTheme(themeName);
    }

    _animate(timestamp) {
      if (this._isDisposed) return;
      this._rafId = window.requestAnimationFrame(this._boundAnimate);

      const rawDt = (timestamp - this._lastTimestamp) / 1000;
      this._lastTimestamp = timestamp;
      const dt = Math.min(Math.max(rawDt, 0.001), 0.05);
      this._elapsed += dt;

      this.lighting.update(dt, this._elapsed);
      this.buddy.update(dt, this._elapsed);
      this.bubbles.update(dt, this._elapsed);
      this.sparkles.update(dt, this._elapsed);

      this.renderer.render(this.scene, this.camera);
    }

    dispose() {
      if (this._isDisposed) return;
      this._isDisposed = true;

      if (this._rafId !== null) {
        window.cancelAnimationFrame(this._rafId);
        this._rafId = null;
      }
      if (this._celebrationSecondWaveTimer !== null) {
        window.clearTimeout(this._celebrationSecondWaveTimer);
        this._celebrationSecondWaveTimer = null;
      }
      if (this._resizeObserver) {
        this._resizeObserver.disconnect();
        this._resizeObserver = null;
      }

      window.removeEventListener("resize", this._boundResize);
      this.canvas.removeEventListener("pointermove", this._boundPointerMove);
      this.canvas.removeEventListener("pointerleave", this._boundPointerLeave);
      this.canvas.removeEventListener("pointerdown", this._boundPointerDown);

      this.buddy.dispose();
      this.bubbles.dispose();
      this.sparkles.dispose();
      this.lighting.dispose();

      if (this._envRenderTarget) {
        this._envRenderTarget.dispose();
        this._envRenderTarget = null;
      }
      this.scene.environment = null;
      this.scene.clear();
      this.renderer.dispose();
    }
  }

  global.CleaningTimeScene = Object.freeze({
    BuddyCharacter,
    BubbleSystem,
    SparkleBurstSystem,
    LightingRig,
    CleaningStageApp,
    ProceduralEnvFactory,
  });
})(window);
