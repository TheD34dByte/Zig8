//! Chip8 instructions functions.

const std = @import("std");
const f = @import("fenster");
const memory = @import("memory.zig");
const display = @import("display.zig");
const keypad = @import("keypad.zig");
const debugPrint = std.debug.print;

var prng = std.Random.DefaultPrng.init(0x1234_5678_9ABC_DEF0);

pub fn initRandom(seed: u64) void {
    prng = std.Random.DefaultPrng.init(seed);
}

pub fn decodeInstruction(opcode: u16) void {
    const nibbles: [4]u4 = @bitCast(opcode);
    const x: u4 = nibbles[2];
    const y: u4 = nibbles[1];
    const n: u4 = nibbles[0];
    const kk: u8 = @truncate(opcode & 0x00FF);
    const nnn: u12 = @truncate(opcode & 0x0FFF);

    // Whole opcodes
    debugPrint("0x{x:0>4} - ", .{opcode});
    switch (nibbles[3]) {
        0x0 => {
            if (opcode == 0x00E0) return clearScreen();
            if (opcode == 0x00EE) return returnFromSubroutine();
            return noOperation();
        },
        0x1 => return jumpTo(nnn),
        0x2 => return callSubroutine(nnn),
        0x3 => return skipIfEqual(x, kk),
        0x4 => return skipIfNotEqual(x, kk),
        0x5 => return skipIfEqual(x, memory.readRegister(y)),
        0x6 => return loadInRegister(x, kk),
        0x7 => return addToRegister(x, kk),
        0x8 => switch (n) {
            0x0 => return transferRegister(x, y),
            0x1 => return registerOr(x, y),
            0x2 => return registerAnd(x, y),
            0x3 => return registerXor(x, y),
            0x4 => return registerAdd(x, y),
            0x5 => return registerSub(x, y),
            0x6 => return registerShr(x, y),
            0x7 => return registerSubN(x, y),
            0xE => return registerShl(x, y),
            else => return noOperation(),
        },
        0x9 => return skipIfNotEqual(x, memory.readRegister(y)),
        0xA => return loadInIndex(nnn),
        0xB => return jumpToV0(nnn),
        0xC => return generateRandomNumber(x, kk),
        0xD => return drawSprite(x, y, n),
        0xE => switch (kk) {
            0x9E => return skipIfKeyHeld(x),
            0xA1 => return skipIfNotKeyHeld(x),
            else => return noOperation(),
        },
        0xF => switch (kk) {
            0x07 => return loadDelayTimerIntoRegister(x),
            0x0A => return waitForKeypressToRegister(x),
            0x15 => return setDelayTimerFromRegister(x),
            0x18 => return setSoundTimerFromRegister(x),
            0x1E => return addRegisterToIndex(x),
            0x29 => return loadFontAddressIntoIndex(x),
            0x33 => return storeBcdInMemory(x),
            0x55 => return storeMultipleRegisters(x),
            0x65 => return loadMultipleRegisters(x),
            else => return noOperation(),
        },
    }
}

pub fn noOperation() void {
    debugPrint("No Operation\n", .{});
}

// 00E0 - CLS
pub fn clearScreen() void {
    debugPrint("Clear screen\n", .{});
    display.clear();
}

// 00EE - RET
pub fn returnFromSubroutine() void {
    debugPrint("Returning from subroutine -> 0x{x:0>3}\n", .{memory.stack[memory.sp]});
    memory.pc = memory.stack[memory.sp];
    memory.sp -= 1;
}

// 1NNN - JP addr
pub fn jumpTo(addr: u12) void {
    debugPrint("Jumping to address 0x{x:0>3}\n", .{addr});
    memory.pc = addr;
}

// 2NNN - CALL addr
pub fn callSubroutine(addr: u12) void {
    debugPrint("Calling subroutine at 0x{x:0>3}\n", .{addr});
    memory.sp += 1;
    memory.stack[memory.sp] = memory.pc;
    memory.pc = addr;
}

// 3XKK / 5XY0 - SE
pub fn skipIfEqual(vx: u4, val: u8) void {
    debugPrint("Skip if V{x} == {}\n", .{ vx, val });
    if (memory.readRegister(vx) == val) {
        memory.pc += 2;
    }
}

// 4XKK / 9XY0 - SNE
pub fn skipIfNotEqual(vx: u4, val: u8) void {
    debugPrint("Skip if V{x} != {}\n", .{ vx, val });
    if (memory.readRegister(vx) != val) {
        memory.pc += 2;
    }
}

// 6XKK - LD Vx, byte
pub fn loadInRegister(vx: u4, val: u8) void {
    debugPrint("Load 0x{x:0>2} -> V{x}\n", .{ val, vx });
    memory.writeRegister(vx, val);
}

// 7XKK - ADD Vx, byte (no carry flag)
pub fn addToRegister(vx: u4, val: u8) void {
    debugPrint("Add 0x{x:0>2} -> V{x}\n", .{ val, vx });
    const result = memory.readRegister(vx) +% val;
    memory.writeRegister(vx, result);
}

// 8XY0 - LD Vx, Vy
pub fn transferRegister(vx: u4, vy: u4) void {
    debugPrint("V{x} <- V{x}\n", .{ vx, vy });
    memory.writeRegister(vx, memory.readRegister(vy));
}

// 8XY1 - OR Vx, Vy
pub fn registerOr(vx: u4, vy: u4) void {
    debugPrint("V{x} | V{x} -> V{x}\n", .{ vx, vy, vx });
    const result = memory.readRegister(vx) | memory.readRegister(vy);
    memory.writeRegister(vx, result);
}

// 8XY2 - AND Vx, Vy
pub fn registerAnd(vx: u4, vy: u4) void {
    debugPrint("V{x} & V{x} -> V{x}\n", .{ vx, vy, vx });
    const result = memory.readRegister(vx) & memory.readRegister(vy);
    memory.writeRegister(vx, result);
}

// 8XY3 - XOR Vx, Vy
pub fn registerXor(vx: u4, vy: u4) void {
    debugPrint("V{x} ^ V{x} -> V{x}\n", .{ vx, vy, vx });
    const result = memory.readRegister(vx) ^ memory.readRegister(vy);
    memory.writeRegister(vx, result);
}

// 8XY4 - ADD Vx, Vy (VF = carry)
pub fn registerAdd(vx: u4, vy: u4) void {
    debugPrint("V{x} + V{x} -> V{x}\n", .{ vx, vy, vx });
    const sum: u16 = @as(u16, memory.readRegister(vx)) + memory.readRegister(vy);
    const flag: u8 = if (sum > 0xFF) 1 else 0;
    memory.writeRegister(vx, @truncate(sum));
    memory.writeRegister(0xF, flag);
}

// 8XY5 - SUB Vx, Vy (VF = NOT borrow: 1 if Vx >= Vy)
pub fn registerSub(vx: u4, vy: u4) void {
    debugPrint("V{x} - V{x} -> V{x}\n", .{ vx, vy, vx });
    const x_val = memory.readRegister(vx);
    const y_val = memory.readRegister(vy);
    const flag: u8 = if (x_val >= y_val) 1 else 0;
    memory.writeRegister(vx, x_val -% y_val);
    memory.writeRegister(0xF, flag);
}

// 8XY6 - SHR Vx {, Vy} (VF = shifted-out LSB)
pub fn registerShr(vx: u4, vy: u4) void {
    debugPrint("V{x} >> 1 (from V{x})\n", .{ vx, vy });
    const val = memory.readRegister(vy);
    const flag: u8 = val & 0x01;
    memory.writeRegister(vx, val >> 1);
    memory.writeRegister(0xF, flag);
}

// 8XY7 - SUBN Vx, Vy (VF = NOT borrow: 1 if Vy >= Vx)
pub fn registerSubN(vx: u4, vy: u4) void {
    debugPrint("V{x} - V{x} -> V{x}\n", .{ vy, vx, vx });
    const x_val = memory.readRegister(vx);
    const y_val = memory.readRegister(vy);
    const flag: u8 = if (y_val >= x_val) 1 else 0;
    memory.writeRegister(vx, y_val -% x_val);
    memory.writeRegister(0xF, flag);
}

// 8XYE - SHL Vx {, Vy} (VF = shifted-out MSB)
pub fn registerShl(vx: u4, vy: u4) void {
    debugPrint("V{x} << 1 (from V{x})\n", .{ vx, vy });
    const val = memory.readRegister(vy);
    const flag: u8 = (val & 0x80) >> 7;
    memory.writeRegister(vx, val << 1);
    memory.writeRegister(0xF, flag);
}

// ANNN - LD I, addr
pub fn loadInIndex(val: u12) void {
    debugPrint("Load 0x{x:0>3} -> I\n", .{val});
    memory.index = val;
}

// BNNN - JP V0, addr
pub fn jumpToV0(addr: u12) void {
    const target = @as(u16, addr) + memory.readRegister(0);
    debugPrint("Jumping to V0 + 0x{x:0>3} (0x{x:0>3})\n", .{ addr, target });
    memory.pc = @truncate(target);
}

// CXKK - RND Vx, byte
pub fn generateRandomNumber(vx: u4, mask: u8) void {
    debugPrint("Generating random number (mask 0x{x:0>2}) -> V{x}\n", .{ mask, vx });
    const val = prng.random().int(u8);
    memory.writeRegister(vx, val & mask);
}

// DXYN - DRW Vx, Vy, nibble
pub fn drawSprite(vx: u4, vy: u4, height: u4) void {
    const x = memory.readRegister(vx);
    const y = memory.readRegister(vy);
    const idx = memory.index;
    debugPrint("Draw {}x8 sprite from 0x{x:0>3} at ({}, {})\n", .{ height, idx, x, y });

    const sprite = memory.memory[idx .. idx + height];
    const collision = display.drawSprite(x, y, sprite);
    memory.writeRegister(0xF, collision);
}

// EX9E - SKP Vx
pub fn skipIfKeyHeld(vx: u4) void {
    const key: u4 = @truncate(memory.readRegister(vx));
    debugPrint("Skip if key {x} (V{x}) is held\n", .{ key, vx });
    if (keypad.held_keys[key]) {
        memory.pc += 2;
    }
}

// EXA1 - SKNP Vx
pub fn skipIfNotKeyHeld(vx: u4) void {
    const key: u4 = @truncate(memory.readRegister(vx));
    debugPrint("Skip if key {x} (V{x}) is NOT held\n", .{ key, vx });
    if (!keypad.held_keys[key]) {
        memory.pc += 2;
    }
}

// FX07 - LD Vx, DT
pub fn loadDelayTimerIntoRegister(vx: u4) void {
    debugPrint("Load Delay Timer ({}) -> V{x}\n", .{ memory.delay_timer, vx });
    memory.writeRegister(vx, memory.delay_timer);
}

// FX0A - LD Vx, K (non-blocking wait for any key press)
pub fn waitForKeypressToRegister(vx: u4) void {
    for (0..16) |k| {
        const key: u4 = @intCast(k);
        if (keypad.pressed_keys[key]) {
            debugPrint("Key {c} pressed -> V{x}\n", .{ f.chip8_to_fenster[key], vx });
            memory.writeRegister(vx, key);
            return;
        }
    }
    debugPrint("Waiting for any keypress -> V{x}\n", .{vx});
    memory.pc -= 2;
}

// FX15 - LD DT, Vx
pub fn setDelayTimerFromRegister(vx: u4) void {
    const val = memory.readRegister(vx);
    debugPrint("Set Delay Timer = {} (from V{x})\n", .{ val, vx });
    memory.delay_timer = val;
}

// FX18 - LD ST, Vx
pub fn setSoundTimerFromRegister(vx: u4) void {
    const val = memory.readRegister(vx);
    debugPrint("Set Sound Timer = {} (from V{x})\n", .{ val, vx });
    memory.sound_timer = val;
}
// FX1E - ADD I, Vx
pub fn addRegisterToIndex(vx: u4) void {
    const val = memory.readRegister(vx);
    debugPrint("Add V{x} (0x{x:0>2}) -> I (0x{x:0>3})\n", .{ vx, val, memory.index });
    memory.index +%= val;
}
// FX29 - LD F, Vx
pub fn loadFontAddressIntoIndex(vx: u4) void {
    const digit: u4 = @truncate(memory.readRegister(vx));
    debugPrint("Load font sprite for {x} (V{x}) -> I\n", .{ digit, vx });
    memory.index = memory.FONTSET_START_ADDR + (@as(u16, digit) * 5);
}
// FX33 - LD B, Vx
pub fn storeBcdInMemory(vx: u4) void {
    const val = memory.readRegister(vx);
    const idx = memory.index;
    debugPrint("Store BCD of {} (V{x}) at I (0x{x:0>3})\n", .{ val, vx, idx });
    memory.memory[idx] = val / 100;
    memory.memory[idx + 1] = (val / 10) % 10;
    memory.memory[idx + 2] = val % 10;
}
// FX55 - LD [I], Vx
pub fn storeMultipleRegisters(vx: u4) void {
    const idx = memory.index;
    debugPrint("Store V0..V{x} at I (0x{x:0>3})\n", .{ vx, idx });
    for (0..@as(usize, vx) + 1) |offset| {
        memory.memory[idx + offset] = memory.readRegister(@intCast(offset));
    }
    memory.index += @as(u16, vx) + 1;
}
// FX65 - LD Vx, [I]
pub fn loadMultipleRegisters(vx: u4) void {
    const idx = memory.index;
    debugPrint("Load V0..V{x} from I (0x{x:0>3})\n", .{ vx, idx });
    for (0..@as(usize, vx) + 1) |offset| {
        memory.writeRegister(@intCast(offset), memory.memory[idx + offset]);
    }
    memory.index += @as(u16, vx) + 1;
}
