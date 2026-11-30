import net.java.games.input.*;
import org.gamecontrolplus.*;
import org.gamecontrolplus.gui.*;

import org.gamecontrolplus.*;
import net.java.games.input.*;

ControlIO control;
ControlDevice gamepad;

int[] moon;
int landingX = 0;

PVector pos = new PVector(320, 60);
PVector speed = new PVector(0, 0);
PVector g = new PVector(0, 1.622);

float a = 0;
float acc = 0;

PImage dino;

// 3:4 aspect ratio
int shipW = 75;
int shipH = 100;

// Landing safety limits
float maxSafeSpeed = 2.5;
float maxSafeAngle = 0.35; // ~20 degrees in radians
boolean landedSafely = false;
String endMessage = "";

// Scoring variables (out of 100.0)
float lastScore = 0.0;
float bestScore = 0.0;
String scoreBreakdown = "";

// Key-hold state flags
boolean upPressed = false;
boolean leftPressed = false;
boolean rightPressed = false;

// Controller state tracking
boolean prevAButton = false;
float stickDeadzone = 0.2;

int WAITING = 1;
int RUNNING = 2;
int FINISHED = 3;
int state = WAITING;

// Astrological ambience background
PGraphics astroBackdrop;
int starCount = 120;
float[] starX, starY, starSize, starPhase, starSpeed;
color[] starColor;
boolean[] starSparkle;

// Occasional shooting star
boolean meteorActive = false;
float meteorX, meteorY, meteorVX, meteorVY;
int meteorLife = 0;
int meteorMaxLife = 36;
int nextMeteorFrame = 180;

void setup() {
  size(640, 640);
  dino = loadImage("yellowTrexx.png");
  initAstroAmbience();
  initController();
  reset();
}

void initController() {
  try {
    control = ControlIO.getInstance(this);
    for (int i = 0; i < control.getNumberOfDevices(); i++) {
      ControlDevice dev = control.getDevice(i);
      String type = dev.getTypeName().toLowerCase();
      String name = dev.getName().toLowerCase();

      if (type.contains("gamepad") || type.contains("stick") || name.contains("xbox") || name.contains("controller")) {
        gamepad = dev;
        gamepad.open();
        println("Controller connected: " + gamepad.getName() + " (" + dev.getTypeName() + ")");
        break;
      }
    }
    if (gamepad == null) {
      println("No controller detected. Using keyboard.");
    }
  } catch (Exception e) {
    println("Controller init skipped: " + e.getMessage());
    gamepad = null;
  }
}

void reset() {
  moon = new int[width / 10 + 1];
  for (int i = 0; i < moon.length; i++) {
    moon[i] = int(random(10));
  }
  // Keep landing pad at least 80px away from left and right screen edges
  landingX = int(random(8, moon.length - 9)) * 10;

  pos = new PVector(width / 2, 60);
  a = 0;
  acc = 0;
  speed = new PVector(0, 0);
  landedSafely = false;
  endMessage = "";
  lastScore = 0.0;
  scoreBreakdown = "";

  upPressed = false;
  leftPressed = false;
  rightPressed = false;
}

void draw() {
  drawAstroAmbience();

  // Poll Xbox A button to start/restart rounds
  checkControllerMenuInput();

  drawMoon();
  drawLandingZone();
  drawShip();
  drawHUD();

  if (state == WAITING) {
    drawWaiting();
  } else if (state == RUNNING) {
    update();
  } else if (state == FINISHED) {
    drawFinished();
  }
}

void initAstroAmbience() {
  // Initialize twinkling starfield
  starX = new float[starCount];
  starY = new float[starCount];
  starSize = new float[starCount];
  starPhase = new float[starCount];
  starSpeed = new float[starCount];
  starColor = new color[starCount];
  starSparkle = new boolean[starCount];

  color[] palette = {
    color(255, 250, 235), // warm starlight
    color(210, 225, 255), // celestial blue-white
    color(255, 226, 165), // antique gold
    color(225, 200, 255)  // astral lavender
  };

  for (int i = 0; i < starCount; i++) {
    starX[i] = random(10, width - 10);
    starY[i] = random(10, height - 42);
    starSize[i] = random(1.2, 3.0);
    starPhase[i] = random(TWO_PI);
    starSpeed[i] = random(0.02, 0.065);
    starColor[i] = palette[int(random(palette.length))];
    starSparkle[i] = (i < 14);
  }

  // Pre-render deep cosmic gradient, nebulae, moon & ringed planet
  astroBackdrop = createGraphics(width, height);
  astroBackdrop.beginDraw();

  // Deep midnight-to-twilight sky gradient
  color skyTop = color(7, 9, 26);
  color skyMid = color(18, 16, 48);
  color skyHorizon = color(36, 22, 64);
  float midY = height * 0.58;
  for (int y = 0; y < height; y++) {
    color c;
    if (y < midY) {
      c = lerpColor(skyTop, skyMid, y / midY);
    } else {
      c = lerpColor(skyMid, skyHorizon, (y - midY) / (height - midY));
    }
    astroBackdrop.stroke(c);
    astroBackdrop.line(0, y, width, y);
  }

  // Layered soft nebula clouds
  drawNebula(astroBackdrop, 150, 190, 340, 230, color(115, 65, 195), 7);
  drawNebula(astroBackdrop, 515, 260, 320, 240, color(45, 125, 175), 6);
  drawNebula(astroBackdrop, 330, 445, 420, 220, color(165, 70, 155), 5);
  drawNebula(astroBackdrop, 320, 290, 260, 260, color(215, 175, 100), 4);

  // Crescent moon & distant ringed planet (Saturn)
  drawCrescentMoon(astroBackdrop, 108, 114, 21);
  drawRingedPlanet(astroBackdrop, 536, 134, 11);

  astroBackdrop.endDraw();
}

void drawNebula(PGraphics pg, float cx, float cy, float maxW, float maxH, color tintCol, int maxAlpha) {
  pg.noStroke();
  int layers = 14;
  for (int i = layers; i >= 1; i--) {
    float t = i / float(layers);
    float layerAlpha = map(i, 1, layers, maxAlpha, 1.5);
    pg.fill(red(tintCol), green(tintCol), blue(tintCol), layerAlpha);
    pg.ellipse(cx, cy, maxW * t, maxH * t);
  }
}

void drawCrescentMoon(PGraphics pg, float cx, float cy, float r) {
  pg.pushMatrix();
  pg.translate(cx, cy);
  pg.rotate(-0.45);
  pg.noStroke();

  // Soft lunar halo
  for (int i = 5; i >= 1; i--) {
    pg.fill(245, 225, 165, 7);
    pg.ellipse(-r * 0.25, 0, r * (1.8 + i * 0.65), r * (1.8 + i * 0.65));
  }

  // True cutout crescent shape (lets night sky show naturally inside curve)
  pg.fill(250, 236, 190, 225);
  pg.beginShape();
  int steps = 28;
  for (int i = 0; i <= steps; i++) {
    float t = map(i, 0, steps, -HALF_PI, HALF_PI);
    pg.vertex(-cos(t) * r, sin(t) * r);
  }
  for (int i = steps; i >= 0; i--) {
    float t = map(i, 0, steps, -HALF_PI, HALF_PI);
    pg.vertex(-cos(t) * (r * 0.42), sin(t) * r);
  }
  pg.endShape(CLOSE);
  pg.popMatrix();
}

void drawRingedPlanet(PGraphics pg, float cx, float cy, float r) {
  pg.pushMatrix();
  pg.translate(cx, cy);
  pg.rotate(-0.32);

  // Subtle glow
  pg.noStroke();
  pg.fill(225, 195, 150, 14);
  pg.ellipse(0, 0, r * 4.4, r * 4.4);

  // Back half of planetary ring
  pg.noFill();
  pg.stroke(235, 208, 150, 110);
  pg.strokeWeight(1.5);
  pg.arc(0, 0, r * 4.2, r * 1.25, PI, TWO_PI);

  // Planet body
  pg.noStroke();
  pg.fill(190, 165, 145, 215);
  pg.ellipse(0, 0, r * 2, r * 2);
  // Subtle planetary band highlight
  pg.fill(235, 215, 180, 95);
  pg.ellipse(-r * 0.22, -r * 0.22, r * 1.1, r * 0.85);

  // Front half of planetary ring
  pg.noFill();
  pg.stroke(245, 220, 165, 165);
  pg.strokeWeight(1.5);
  pg.arc(0, 0, r * 4.2, r * 1.25, 0, PI);

  pg.popMatrix();
}

void drawAstroAmbience() {
  imageMode(CORNER);
  image(astroBackdrop, 0, 0);

  // Twinkling stars & subtle 4-point celestial sparkles
  noStroke();
  for (int i = 0; i < starCount; i++) {
    float twinkle = 0.4 + 0.6 * sin(frameCount * starSpeed[i] + starPhase[i]);
    color c = starColor[i];
    float starAlpha = twinkle * 225;

    fill(red(c), green(c), blue(c), starAlpha);
    ellipse(starX[i], starY[i], starSize[i], starSize[i]);

    if (starSparkle[i]) {
      drawSparkle(starX[i], starY[i], 4.5 + twinkle * 4.0, c, starAlpha * 0.85);
    }
  }

  // Occasional shooting star gliding across the upper cosmos
  updateAndDrawMeteor();
  strokeWeight(1);
}

void drawSparkle(float x, float y, float len, color c, float sparkleAlpha) {
  stroke(red(c), green(c), blue(c), sparkleAlpha);
  strokeWeight(1);
  line(x - len, y, x + len, y);
  line(x, y - len, x, y + len);
  noStroke();
  fill(255, 252, 240, sparkleAlpha * 0.55);
  ellipse(x, y, len * 0.55, len * 0.55);
}

void updateAndDrawMeteor() {
  if (!meteorActive && frameCount >= nextMeteorFrame) {
    meteorActive = true;
    meteorLife = 0;
    meteorMaxLife = int(random(28, 42));
    boolean fromLeft = random(1) < 0.5;
    meteorX = fromLeft ? random(40, width * 0.45) : random(width * 0.55, width - 40);
    meteorY = random(35, height * 0.35);
    meteorVX = fromLeft ? random(5.5, 8.5) : random(-8.5, -5.5);
    meteorVY = random(2.2, 4.2);
  }

  if (meteorActive) {
    meteorX += meteorVX;
    meteorY += meteorVY;
    meteorLife++;

    float progress = meteorLife / float(meteorMaxLife);
    float fade = sin(progress * PI);
    float tailX = meteorX - meteorVX * 6.0;
    float tailY = meteorY - meteorVY * 6.0;

    stroke(220, 232, 255, fade * 150);
    strokeWeight(1.5);
    line(tailX, tailY, meteorX, meteorY);

    noStroke();
    fill(255, 250, 230, fade * 230);
    ellipse(meteorX, meteorY, 3.5, 3.5);

    if (meteorLife >= meteorMaxLife) {
      meteorActive = false;
      nextMeteorFrame = frameCount + int(random(220, 480));
    }
  }
}

boolean isAButtonPressed() {
  if (gamepad == null) return false;
  // Standard XInput / Xbox button 0 is 'A'
  if (gamepad.getNumberOfButtons() > 0 && gamepad.getButton(0).pressed()) {
    return true;
  }
  return false;
}

float getControllerSteer() {
  if (gamepad == null) return 0;
  float steer = 0;

  // Left Analog Stick X-axis (Left/Right ONLY)
  for (int i = 0; i < gamepad.getNumberOfSliders(); i++) {
    ControlSlider s = gamepad.getSlider(i);
    String sName = s.getName().toLowerCase();

    if (sName.equals("x axis") || sName.equals("x")) {
      float val = s.getValue();
      if (abs(val) > stickDeadzone) {
        steer = val;
      }
      break;
    }
  }

  // D-Pad Left / Right via Hat (POV)
  try {
    ControlHat dpad = gamepad.getHat(0);
    if (dpad != null) {
      if (dpad.left() || dpad.getX() < -0.5) steer = -1.0;
      if (dpad.right() || dpad.getX() > 0.5) steer = 1.0;
    }
  } catch (Exception e) {
    // Ignore if D-pad isn't exposed as a hat
  }

  // Fallback: D-Pad Left / Right exposed as buttons on some XInput drivers
  for (int i = 0; i < gamepad.getNumberOfButtons(); i++) {
    ControlButton b = gamepad.getButton(i);
    String bName = b.getName().toLowerCase();
    if (b.pressed()) {
      if (bName.contains("left")) steer = -1.0;
      if (bName.contains("right")) steer = 1.0;
    }
  }

  return constrain(steer, -1.0, 1.0);
}

void checkControllerMenuInput() {
  boolean aNow = isAButtonPressed();
  // Trigger on fresh button press
  if (aNow && !prevAButton) {
    if (state == WAITING) {
      state = RUNNING;
    } else if (state == FINISHED) {
      reset();
      state = RUNNING;
    }
  }
  prevAButton = aNow;
}

void drawMoon() {
  stroke(225, 208, 168);
  strokeWeight(1.5);
  fill(62, 56, 86);
  beginShape();
  vertex(0, height);
  for (int i = 0; i < moon.length; i++) {
    vertex(i * 10, height - 20 - moon[i]);
  }
  vertex(width, height);
  endShape(CLOSE);
  strokeWeight(1);
}

void drawLandingZone() {
  stroke(225, 230, 248);
  fill(135, 145, 175, 235);
  rect(landingX - 30, height - 50, 60, 10);
  line(landingX - 30, height - 20 - moon[landingX / 10 - 3], landingX - 20, height - 40);
  line(landingX + 30, height - 20 - moon[landingX / 10 + 3], landingX + 20, height - 40);

  // Small center target marker on the pad
  stroke(255, 90, 95);
  strokeWeight(2);
  line(landingX, height - 50, landingX, height - 42);
  strokeWeight(1);
}

void drawShip() {
  pushMatrix();
  translate(pos.x, pos.y);
  rotate(a);

  // Blue thruster clouds
  if (acc > 0.01) {
    noStroke();

    fill(100, 220, 255, 180);
    ellipse(-14, 22, 16, 13);

    fill(50, 170, 255, 150);
    ellipse(-26, 30, 20, 16);

    fill(150, 240, 255, 180);
    ellipse(-38, 38, 15, 13);
  }

  imageMode(CENTER);
  image(dino, 0, 0, shipW, shipH);
  imageMode(CORNER);

  popMatrix();
}

void drawHUD() {
  float currentSpeed = speed.mag();
  float currentAngle = abs(normalizeAngle(a));

  textAlign(LEFT);
  if (currentSpeed > maxSafeSpeed) {
    fill(255, 105, 115);
  } else {
    fill(115, 235, 165);
  }
  text("Speed: " + nf(currentSpeed, 1, 2) + " / " + nf(maxSafeSpeed, 1, 2), 12, 22);

  if (currentAngle > maxSafeAngle) {
    fill(255, 105, 115);
  } else {
    fill(115, 235, 165);
  }
  text("Tilt: " + int(degrees(currentAngle)) + "° / " + int(degrees(maxSafeAngle)) + "°", 12, 40);

  // Best score & input indicator in top-right corner
  textAlign(RIGHT);
  fill(245, 230, 190);
  text("Best Score: " + nf(bestScore, 1, 1), width - 12, 22);
  fill(185, 180, 220);
  text(gamepad != null ? "Xbox Controller Ready" : "Keyboard Mode", width - 12, 40);
}

// Normalizes angle into [-PI, PI] so full 360° spins still register upright as 0
float normalizeAngle(float angle) {
  angle = angle % TWO_PI;
  if (angle > PI) angle -= TWO_PI;
  if (angle < -PI) angle += TWO_PI;
  return angle;
}

void update() {
  // Combine keyboard and Xbox controller steering
  float steerInput = 0;
  if (leftPressed) steerInput -= 1.0;
  if (rightPressed) steerInput += 1.0;

  float padSteer = getControllerSteer();
  if (abs(padSteer) > 0) {
    steerInput = padSteer;
  }
  a += steerInput * 0.05;

  // Combine keyboard UP and Xbox 'A' button for thrust
  boolean thrustActive = upPressed || isAButtonPressed();
  if (thrustActive) {
    acc = 0.06;
  } else if (acc > 0) {
    acc *= 0.92;
    if (acc < 0.002) acc = 0;
  }

  PVector f = new PVector(cos(a + PI / 2) * -acc, sin(a + PI / 2) * -acc);
  PVector gDelta = new PVector(g.x / frameRate, g.y / frameRate);
  speed.add(gDelta);
  speed.add(f);
  pos.add(speed);

  // Block from flying above the top edge of the canvas
  if (pos.y < shipH / 2) {
    pos.y = shipH / 2;
    if (speed.y < 0) {
      speed.y = 0;
    }
  }

  // Wrap around horizontally when crossing left or right edges
  if (pos.x < 0) {
    pos.x = width;
  } else if (pos.x > width) {
    pos.x = 0;
  }

  // Landing platform & ground collision check
  if (pos.x > landingX - 40 && pos.x < landingX + 40 && pos.y > height - 50 - shipH / 2) {
    pos.y = height - 50 - shipH / 2;
    evaluateLanding();
    state = FINISHED;
    acc = 0;
  } else if (pos.y > height - 20 - shipH / 2) {
    pos.y = height - 20 - shipH / 2;
    landedSafely = false;
    lastScore = 0.0;
    endMessage = "you missed the platform!";
    state = FINISHED;
    acc = 0;
  }
}

void evaluateLanding() {
  float impactSpeed = speed.mag();
  float impactTilt = abs(normalizeAngle(a));

  boolean tooFast = impactSpeed > maxSafeSpeed;
  boolean tooTilted = impactTilt > maxSafeAngle;

  if (!tooFast && !tooTilted) {
    landedSafely = true;
    endMessage = "you landed the T-Rex safely!";

    // Center accuracy score (0.0 to 60.0 pts)
    float distFromCenter = abs(pos.x - landingX);
    float centerPoints = constrain(map(distFromCenter, 0, 40, 60.0, 0.0), 0.0, 60.0);

    // Tilt accuracy score (0.0 to 40.0 pts; less tilt = more points)
    float anglePoints = constrain(map(impactTilt, 0, maxSafeAngle, 40.0, 0.0), 0.0, 40.0);

    // Round to 1 decimal place
    lastScore = round((centerPoints + anglePoints) * 10.0) / 10.0;
    scoreBreakdown = "Center: " + nf(centerPoints, 1, 1) + " / 60.0   |   Angle: " + nf(anglePoints, 1, 1) + " / 40.0";

    if (lastScore > bestScore) {
      bestScore = lastScore;
    }
  } else {
    landedSafely = false;
    lastScore = 0.0;
    scoreBreakdown = "";

    if (tooFast && tooTilted) {
      endMessage = "crashed! too fast & too tilted!";
    } else if (tooFast) {
      endMessage = "crashed! landed too fast!";
    } else {
      endMessage = "crashed! landed too tilted!";
    }
  }
}

void drawWaiting() {
  rectMode(CENTER);
  fill(12, 12, 34, 175);
  stroke(230, 198, 130, 110);
  rect(width / 2, height / 2 - 4, 240, 34, 10);
  rectMode(CORNER);

  textAlign(CENTER);
  fill(248, 240, 220);
  text(gamepad != null ? "Press A (or click mouse) to start" : "Click mouse to start", width / 2, height / 2);
}

void drawFinished() {
  rectMode(CENTER);
  fill(12, 12, 34, 195);
  stroke(230, 198, 130, 115);
  rect(width / 2, height / 2 + 12, 360, 112, 12);
  rectMode(CORNER);

  textAlign(CENTER);
  fill(landedSafely ? color(115, 235, 165) : color(255, 105, 115));
  text(endMessage, width / 2, height / 2 - 20);

  fill(248, 240, 220);
  text("Score: " + nf(lastScore, 1, 1) + " / 100.0", width / 2, height / 2 + 5);

  if (landedSafely) {
    fill(195, 190, 230);
    text(scoreBreakdown, width / 2, height / 2 + 25);
  }

  fill(235, 215, 170);
  text(gamepad != null ? "Press A (or click) to restart" : "click to restart", width / 2, height / 2 + 50);
}

void mousePressed() {
  if (state == WAITING) {
    state = RUNNING;
  } else if (state == FINISHED) {
    reset();
    state = RUNNING;
  }
}

void keyPressed() {
  if (keyCode == LEFT) {
    leftPressed = true;
  }
  if (keyCode == RIGHT) {
    rightPressed = true;
  }
  if (keyCode == UP) {
    upPressed = true;
  }
}

void keyReleased() {
  if (keyCode == LEFT) {
    leftPressed = false;
  }
  if (keyCode == RIGHT) {
    rightPressed = false;
  }
  if (keyCode == UP) {
    upPressed = false;
  }
}
