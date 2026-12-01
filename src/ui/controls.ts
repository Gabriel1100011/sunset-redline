import type { InputState } from '../game/types';

export interface GamepadCallbacks {
  onInteract: () => void;
  onPauseToggle: () => void;
  onConfirmAction: () => void;
}

export class GamepadController {
  private keys = new Set<string>();
  private touchLeft = false;
  private touchRight = false;
  private touchGas = false;
  private touchBrake = false;
  private touchBoost = false;

  private dpadPointerId: number | null = null;
  private gasPointers = new Set<number>();
  private brakePointers = new Set<number>();
  private boostPointers = new Set<number>();

  private dpadZone: HTMLElement;
  private btnLeft: HTMLElement;
  private btnRight: HTMLElement;
  private btnGas: HTMLElement;
  private btnBrake: HTMLElement;
  private btnBoost: HTMLElement;
  private callbacks: GamepadCallbacks;

  constructor(callbacks: GamepadCallbacks) {
    this.callbacks = callbacks;
    this.dpadZone = document.getElementById('dpad-zone')!;
    this.btnLeft = document.getElementById('btn-left')!;
    this.btnRight = document.getElementById('btn-right')!;
    this.btnGas = document.getElementById('btn-gas')!;
    this.btnBrake = document.getElementById('btn-brake')!;
    this.btnBoost = document.getElementById('btn-boost')!;

    this.bindDpad();
    this.bindActionButton(this.btnGas, this.gasPointers, (v) => (this.touchGas = v));
    this.bindActionButton(this.btnBrake, this.brakePointers, (v) => (this.touchBrake = v));
    this.bindActionButton(this.btnBoost, this.boostPointers, (v) => (this.touchBoost = v));
    this.bindKeyboard();
  }

  private hapticTap() {
    try {
      if (typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
        navigator.vibrate(7);
      }
    } catch {
      // Ignore unsupported environments
    }
  }

  private bindDpad() {
    const updateSteerFromEvent = (e: PointerEvent) => {
      const rect = this.dpadZone.getBoundingClientRect();
      const relX = (e.clientX - rect.left) / Math.max(1, rect.width);
      // Small deadzone in exact center (0.44..0.56) allows rocking left <-> right cleanly
      if (relX < 0.48) {
        this.touchLeft = true;
        this.touchRight = false;
      } else if (relX > 0.52) {
        this.touchLeft = false;
        this.touchRight = true;
      } else {
        this.touchLeft = false;
        this.touchRight = false;
      }
      this.syncVisuals();
    };

    this.dpadZone.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      this.callbacks.onInteract();
      this.hapticTap();
      this.dpadPointerId = e.pointerId;
      try {
        this.dpadZone.setPointerCapture(e.pointerId);
      } catch {
        // Ignore
      }
      updateSteerFromEvent(e);
    });

    this.dpadZone.addEventListener('pointermove', (e) => {
      if (e.pointerId !== this.dpadPointerId) return;
      e.preventDefault();
      updateSteerFromEvent(e);
    });

    const releaseDpad = (e: PointerEvent) => {
      if (e.pointerId !== this.dpadPointerId) return;
      this.dpadPointerId = null;
      this.touchLeft = false;
      this.touchRight = false;
      this.syncVisuals();
    };

    this.dpadZone.addEventListener('pointerup', releaseDpad);
    this.dpadZone.addEventListener('pointercancel', releaseDpad);
    this.dpadZone.addEventListener('lostpointercapture', () => {
      this.dpadPointerId = null;
      this.touchLeft = false;
      this.touchRight = false;
      this.syncVisuals();
    });
  }

  private bindActionButton(
    el: HTMLElement,
    activeSet: Set<number>,
    setter: (pressed: boolean) => void,
  ) {
    el.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      this.callbacks.onInteract();
      this.hapticTap();
      activeSet.add(e.pointerId);
      try {
        el.setPointerCapture(e.pointerId);
      } catch {
        // Ignore
      }
      setter(true);
      this.syncVisuals();
    });

    const release = (e: PointerEvent) => {
      activeSet.delete(e.pointerId);
      if (activeSet.size === 0) {
        setter(false);
        this.syncVisuals();
      }
    };

    el.addEventListener('pointerup', release);
    el.addEventListener('pointercancel', release);
    el.addEventListener('lostpointercapture', () => {
      activeSet.clear();
      setter(false);
      this.syncVisuals();
    });
  }

  private bindKeyboard() {
    window.addEventListener('keydown', (e) => {
      if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].includes(e.code)) {
        e.preventDefault();
      }
      this.callbacks.onInteract();

      if (e.code === 'Escape' || e.code === 'KeyP') {
        if (!e.repeat) this.callbacks.onPauseToggle();
        return;
      }
      if (e.code === 'Enter' && !e.repeat) {
        this.callbacks.onConfirmAction();
        return;
      }

      this.keys.add(e.code);
      this.syncVisuals();
    });

    window.addEventListener('keyup', (e) => {
      this.keys.delete(e.code);
      this.syncVisuals();
    });

    window.addEventListener('blur', () => {
      this.keys.clear();
      this.touchLeft = false;
      this.touchRight = false;
      this.touchGas = false;
      this.touchBrake = false;
      this.touchBoost = false;
      this.gasPointers.clear();
      this.brakePointers.clear();
      this.boostPointers.clear();
      this.dpadPointerId = null;
      this.syncVisuals();
    });
  }

  public getInputState(): InputState {
    const left = this.touchLeft || this.keys.has('ArrowLeft') || this.keys.has('KeyA');
    const right = this.touchRight || this.keys.has('ArrowRight') || this.keys.has('KeyD');
    const gas = this.touchGas || this.keys.has('ArrowUp') || this.keys.has('KeyW');
    const brake = this.touchBrake || this.keys.has('ArrowDown') || this.keys.has('KeyS');
    const boost =
      this.touchBoost ||
      this.keys.has('Space') ||
      this.keys.has('ShiftLeft') ||
      this.keys.has('ShiftRight') ||
      this.keys.has('KeyX') ||
      this.keys.has('KeyZ');

    return {
      left,
      right,
      gas,
      brake,
      boost,
      steerAxis: (right ? 1 : 0) - (left ? 1 : 0),
    };
  }

  public syncVisuals(autoGasActive = false) {
    const st = this.getInputState();
    this.btnLeft.classList.toggle('is-pressed', st.left);
    this.btnRight.classList.toggle('is-pressed', st.right);
    this.btnGas.classList.toggle('is-pressed', st.gas || (autoGasActive && !st.brake));
    this.btnBrake.classList.toggle('is-pressed', st.brake);
    this.btnBoost.classList.toggle('is-pressed', st.boost);
  }
}
