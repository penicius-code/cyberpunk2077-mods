// ForceStun 1.3.0: shock add-on (1.2.1: RAM cost; 1.2.2: review fixes; 1.2.3: Mod Settings Debug log ->
// FTLog lines in the CET gamelog.log, default off).
// 1.3.0 (2026-12-01): tap = single target (20 base damage, 4 RAM); holding the key 0.3 s = area zap (the aimed
// target and every enemy within 7 m of it, 100 base damage, 15 RAM flat). Damage scales by faction (prone x1.5,
// hardened x0.5, Animals x0.75) and prone targets are stunned 10 s.
// The CET hotkey (bin\x64\plugins\cyber_engine_tweaks\mods\ForceStun\init.lua) picks the NPC and calls
// ForceStunShockSystem.Shock(target) or ShockArea(target). This file applies the stun with the Mod Settings duration, the silent shock
// damage (a would-be kill becomes an Unconscious knockout; 1.2.4: was System Collapse), the electrified look and the experimental options.
// Records: r6\tweaks\ForceStun\ForceStunShock.yaml. No hooks, no saved state.

enum ForceStunShockLook {
  Arcs = 0,
  Glitch = 1,
  Both = 2
}

enum ForceStunShockExperimental {
  Off = 0,
  ChromeOffline = 1,
  ConvulseAfterStun = 2,
  ConvulseAtOnce = 3
}

public class ForceStunShockSettings extends ScriptableSystem {
  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Stun")
  @runtimeProperty("ModSettings.category.order", "1")
  @runtimeProperty("ModSettings.displayName", "Stun duration (s)")
  @runtimeProperty("ModSettings.description", "How long N keeps the target stunned (and grabbable for Savage Sling). Vanilla stun: 4.6 s. After a stun the game makes the target stun-immune for a short while.")
  @runtimeProperty("ModSettings.step", "0.1")
  @runtimeProperty("ModSettings.min", "0.5")
  @runtimeProperty("ModSettings.max", "30.0")
  public let stunDuration: Float = 4.6;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Stun")
  @runtimeProperty("ModSettings.category.order", "1")
  @runtimeProperty("ModSettings.displayName", "Stun duration on shock-prone targets (s)")
  @runtimeProperty("ModSettings.description", "Stun time for targets whose chrome is prone to the shock (Maelstrom, Scavengers and their androids). Used when Faction susceptibility is on.")
  @runtimeProperty("ModSettings.step", "0.1")
  @runtimeProperty("ModSettings.min", "0.5")
  @runtimeProperty("ModSettings.max", "30.0")
  public let proneStunDuration: Float = 10.0;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Stun")
  @runtimeProperty("ModSettings.category.order", "1")
  @runtimeProperty("ModSettings.displayName", "Tap RAM cost")
  @runtimeProperty("ModSettings.description", "Flat RAM taken per tap (perks and cyberdeck don't change it). Not enough RAM: nothing happens. A tap that stuns nobody costs nothing. 0 = free.")
  @runtimeProperty("ModSettings.step", "1")
  @runtimeProperty("ModSettings.min", "0")
  @runtimeProperty("ModSettings.max", "20")
  public let ramCost: Int32 = 4;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Shock")
  @runtimeProperty("ModSettings.category.order", "2")
  @runtimeProperty("ModSettings.displayName", "Tap shock damage (HP)")
  @runtimeProperty("ModSettings.description", "Base health taken from the target on a tap, before Faction susceptibility. Silent: no aggro, no crime, ignores armor. If it would kill, the target is knocked out instead (falls unconscious, like a non-lethal takedown); bosses and knockout-immune targets stop at 1 HP. 0 = no damage.")
  @runtimeProperty("ModSettings.step", "1")
  @runtimeProperty("ModSettings.min", "0")
  @runtimeProperty("ModSettings.max", "500")
  public let damage: Int32 = 20;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Shock")
  @runtimeProperty("ModSettings.category.order", "2")
  @runtimeProperty("ModSettings.displayName", "Electrified effect duration (s)")
  @runtimeProperty("ModSettings.description", "How long the target's cyberware visibly shorts out. Can outlast the stun. 0 = no effect.")
  @runtimeProperty("ModSettings.step", "0.5")
  @runtimeProperty("ModSettings.min", "0.0")
  @runtimeProperty("ModSettings.max", "30.0")
  public let electrifiedDuration: Float = 5.0;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Shock")
  @runtimeProperty("ModSettings.category.order", "2")
  @runtimeProperty("ModSettings.displayName", "Electrified look")
  @runtimeProperty("ModSettings.description", "Short Circuit arcs, the Cyberware Malfunction glitch (with its sound), or both at once. Look only.")
  @runtimeProperty("ModSettings.displayValues.Arcs", "Short Circuit arcs")
  @runtimeProperty("ModSettings.displayValues.Glitch", "Malfunction glitch")
  @runtimeProperty("ModSettings.displayValues.Both", "Both")
  public let look: ForceStunShockLook = ForceStunShockLook.Both;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Area zap (hold the key)")
  @runtimeProperty("ModSettings.category.order", "3")
  @runtimeProperty("ModSettings.displayName", "Hold time (s)")
  @runtimeProperty("ModSettings.description", "Holding the key this long fires the area zap. A shorter press is the single-target tap, which fires when the key is released.")
  @runtimeProperty("ModSettings.step", "0.05")
  @runtimeProperty("ModSettings.min", "0.15")
  @runtimeProperty("ModSettings.max", "1.0")
  public let holdTime: Float = 0.3;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Area zap (hold the key)")
  @runtimeProperty("ModSettings.category.order", "3")
  @runtimeProperty("ModSettings.displayName", "Area radius (m)")
  @runtimeProperty("ModSettings.description", "The area zap hits the aimed target and every enemy within this distance of it: hostile NPCs, or NPCs of the target's own faction. Never friends, companions, vendors or civilians.")
  @runtimeProperty("ModSettings.step", "0.5")
  @runtimeProperty("ModSettings.min", "1.0")
  @runtimeProperty("ModSettings.max", "20.0")
  public let areaRadius: Float = 7.0;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Area zap (hold the key)")
  @runtimeProperty("ModSettings.category.order", "3")
  @runtimeProperty("ModSettings.displayName", "Area shock damage (HP)")
  @runtimeProperty("ModSettings.description", "Base health taken from every target of the area zap, before Faction susceptibility. Same silent damage and knockout rule as the tap. 0 = no damage.")
  @runtimeProperty("ModSettings.step", "5")
  @runtimeProperty("ModSettings.min", "0")
  @runtimeProperty("ModSettings.max", "1000")
  public let areaDamage: Int32 = 100;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Area zap (hold the key)")
  @runtimeProperty("ModSettings.category.order", "3")
  @runtimeProperty("ModSettings.displayName", "Area RAM cost")
  @runtimeProperty("ModSettings.description", "Flat RAM taken per area zap, whatever the number of targets. Not enough RAM: nothing happens. 0 = free.")
  @runtimeProperty("ModSettings.step", "1")
  @runtimeProperty("ModSettings.min", "0")
  @runtimeProperty("ModSettings.max", "50")
  public let areaRamCost: Int32 = 15;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Faction susceptibility")
  @runtimeProperty("ModSettings.category.order", "4")
  @runtimeProperty("ModSettings.displayName", "Faction susceptibility")
  @runtimeProperty("ModSettings.description", "On: shock damage (tap and area) scales with the target's chrome, and prone targets are stunned longer. Prone: Maelstrom, Scavengers and their androids. Hardened: Tyger Claws, Voodoo Boys, Arasaka, NetWatch, Militech, 6th Street, Kang Tao, Biotechnica, MaxTac, netrunners, bosses. Animals x0.75. Off: everyone takes the base damage and the normal stun.")
  public let factionScaling: Bool = true;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Faction susceptibility")
  @runtimeProperty("ModSettings.category.order", "4")
  @runtimeProperty("ModSettings.displayName", "Damage on prone targets (%)")
  @runtimeProperty("ModSettings.description", "Share of the base damage a shock-prone target takes. 150 = the Short Circuit factor Cyberslop Quickhack Realism uses on heavy chrome.")
  @runtimeProperty("ModSettings.step", "5")
  @runtimeProperty("ModSettings.min", "100")
  @runtimeProperty("ModSettings.max", "300")
  public let proneMult: Int32 = 150;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Faction susceptibility")
  @runtimeProperty("ModSettings.category.order", "4")
  @runtimeProperty("ModSettings.displayName", "Damage on hardened targets (%)")
  @runtimeProperty("ModSettings.description", "Share of the base damage a target with ICE / surge protection takes.")
  @runtimeProperty("ModSettings.step", "5")
  @runtimeProperty("ModSettings.min", "0")
  @runtimeProperty("ModSettings.max", "100")
  public let hardenedMult: Int32 = 50;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Experimental")
  @runtimeProperty("ModSettings.category.order", "5")
  @runtimeProperty("ModSettings.displayName", "Electrified gameplay (experimental)")
  @runtimeProperty("ModSettings.description", "For the electrified time. Chrome offline: the target can't use cyberware (like the Cyberware Malfunction quickhack), the stun is kept. Convulsions after the stun: chrome offline, and when the stun ends the target convulses for the rest of the electrified time (skipped if grabbed or down). Convulsions at once: starts right away and replaces the stun, so the Savage Sling grab is lost.")
  @runtimeProperty("ModSettings.displayValues.Off", "Off (look only)")
  @runtimeProperty("ModSettings.displayValues.ChromeOffline", "Chrome offline")
  @runtimeProperty("ModSettings.displayValues.ConvulseAfterStun", "Chrome offline + convulsions after the stun")
  @runtimeProperty("ModSettings.displayValues.ConvulseAtOnce", "Chrome offline + convulsions at once")
  public let experimental: ForceStunShockExperimental = ForceStunShockExperimental.Off;

  @runtimeProperty("ModSettings.mod", "ForceStun")
  @runtimeProperty("ModSettings.category", "Debug")
  @runtimeProperty("ModSettings.category.order", "6")
  @runtimeProperty("ModSettings.displayName", "Debug log")
  @runtimeProperty("ModSettings.description", "On: every press writes the target, HP, damage, RAM, immunity and the result to the CET gamelog.log. For testing.")
  public let debugLog: Bool = false;

  @if(ModuleExists("ModSettingsModule"))
  private func OnAttach() -> Void {
    ModSettings.RegisterListenerToClass(this);
  }

  @if(ModuleExists("ModSettingsModule"))
  private func OnDetach() -> Void {
    ModSettings.UnregisterListenerToClass(this);
  }

  public static func Get(game: GameInstance) -> ref<ForceStunShockSettings> {
    return GameInstance.GetScriptableSystemsContainer(game).Get(n"ForceStunShockSettings") as ForceStunShockSettings;
  }

  public static func Log(game: GameInstance, msg: String) -> Void {
    let s: ref<ForceStunShockSettings> = ForceStunShockSettings.Get(game);
    if IsDefined(s) && s.debugLog {
      FTLog("[ForceStun] " + msg);
    }
  }
}

// Sets an effect's remaining time once a waited-for effect is gone (Buttslinger's 0.2 s Opening re-applies
// ActualStun when it ends, which resets it to 4.6 s). elapsed counts world time already spent since the apply.
public class ForceStunDurationCallback extends DelayCallback {
  public let game: GameInstance;
  public let target: EntityID;
  public let effect: TweakDBID;
  public let waitFor: TweakDBID;
  public let seconds: Float;
  public let elapsed: Float;
  public let tries: Int32;

  public func Call() -> Void {
    let ses: ref<StatusEffectSystem> = GameInstance.GetStatusEffectSystem(this.game);
    let next: ref<ForceStunDurationCallback>;
    let left: Float;
    if !IsDefined(ses) {
      return;
    }
    if TDBID.IsValid(this.waitFor) && ses.HasStatusEffect(this.target, this.waitFor) && this.tries < 30 {
      next = new ForceStunDurationCallback();
      next.game = this.game;
      next.target = this.target;
      next.effect = this.effect;
      next.waitFor = this.waitFor;
      next.seconds = this.seconds;
      next.elapsed = this.elapsed + 0.1;
      next.tries = this.tries + 1;
      GameInstance.GetDelaySystem(this.game).DelayCallback(next, 0.1, true);
      return;
    }
    if !ses.HasStatusEffect(this.target, this.effect) {
      return;
    }
    left = this.seconds - this.elapsed;
    ForceStunShockSettings.Log(this.game, "timer " + TDBID.ToStringDEBUG(this.effect) + " left " + FloatToString(left) + " after " + IntToString(this.tries) + " waits");
    if left > 0.05 {
      ses.SetStatusEffectRemainingDuration(this.target, this.effect, left);
    } else {
      ses.RemoveStatusEffect(this.target, this.effect);
    }
  }
}

// Starts the convulsions when the stun ends, for the rest of the electrified time.
public class ForceStunConvulseCallback extends DelayCallback {
  public let game: GameInstance;
  public let target: EntityID;
  public let seconds: Float;

  public let tries: Int32;

  public func Call() -> Void {
    let npc: ref<ScriptedPuppet> = GameInstance.FindEntityByID(this.game, this.target) as ScriptedPuppet;
    let ses: ref<StatusEffectSystem> = GameInstance.GetStatusEffectSystem(this.game);
    let stuns: array<ref<StatusEffect>>;
    let wait: Float = 0.0;
    let i: Int32 = 0;
    let next: ref<ForceStunConvulseCallback>;
    if !IsDefined(npc) || !IsDefined(ses) || !ScriptedPuppet.IsActive(npc) {
      return;
    }
    // Still stunned (the stun was refreshed by another press): wait for its end, shorten the convulsions to match.
    ses.GetAppliedEffectsOfType(this.target, gamedataStatusEffectType.Stunned, stuns);
    while i < ArraySize(stuns) {
      wait = MaxF(wait, stuns[i].GetRemainingDuration());
      i += 1;
    }
    if wait > 0.05 {
      if this.seconds - wait < 0.5 || this.tries >= 10 {
        return;
      }
      next = new ForceStunConvulseCallback();
      next.game = this.game;
      next.target = this.target;
      next.seconds = this.seconds - wait;
      next.tries = this.tries + 1;
      GameInstance.GetDelaySystem(this.game).DelayCallback(next, wait, true);
      return;
    }
    if ses.HasStatusEffectOfType(this.target, gamedataStatusEffectType.Grapple) {
      ForceStunShockSettings.Log(this.game, "convulse skipped: target grabbed");
      return;
    }
    if IsDefined(npc as NPCPuppet) && (npc as NPCPuppet).IsRagdolling() {
      ForceStunShockSettings.Log(this.game, "convulse skipped: target ragdolling");
      return;
    }
    ForceStunShockSettings.Log(this.game, "convulse after stun for " + FloatToString(this.seconds) + " s");
    ForceStunShockSystem.ApplyTimed(this.game, this.target, t"BaseStatusEffect.ForceStunConvulse", this.seconds, TDBID.None());
  }
}

public class ForceStunShockSystem extends ScriptableSystem {
  public static func Get(game: GameInstance) -> ref<ForceStunShockSystem> {
    return GameInstance.GetScriptableSystemsContainer(game).Get(n"ForceStunShockSystem") as ForceStunShockSystem;
  }

  // Apply an effect and give it `seconds`, re-checked 0.1 s later (or once waitFor is gone).
  public static func ApplyTimed(game: GameInstance, target: EntityID, effect: TweakDBID, seconds: Float, waitFor: TweakDBID) -> Void {
    GameInstance.GetStatusEffectSystem(game).ApplyStatusEffect(target, effect);
    ForceStunShockSystem.SetTimed(game, target, effect, seconds, waitFor);
  }

  // Give an applied effect `seconds` now and again 0.1 s later (or once waitFor is gone).
  public static func SetTimed(game: GameInstance, target: EntityID, effect: TweakDBID, seconds: Float, waitFor: TweakDBID) -> Void {
    let cb: ref<ForceStunDurationCallback>;
    GameInstance.GetStatusEffectSystem(game).SetStatusEffectRemainingDuration(target, effect, seconds);
    cb = new ForceStunDurationCallback();
    cb.game = game;
    cb.target = target;
    cb.effect = effect;
    cb.waitFor = waitFor;
    cb.seconds = seconds;
    cb.elapsed = 0.1;
    cb.tries = 0;
    GameInstance.GetDelaySystem(game).DelayCallback(cb, 0.1, true);
  }

  // The vanilla immunity test (DamageSystem): god mode Invulnerable blocks Debuff effects, any immunity stat > 0 blocks.
  public static func IsImmune(npc: ref<ScriptedPuppet>, effect: TweakDBID) -> Bool {
    let record: ref<StatusEffect_Record> = TweakDBInterface.GetStatusEffectRecord(effect);
    let stats: array<wref<Stat_Record>>;
    let statsSystem: ref<StatsSystem> = GameInstance.GetStatsSystem(npc.GetGame());
    let i: Int32 = 0;
    if !IsDefined(record) {
      return true;
    }
    if GameInstance.GetGodModeSystem(npc.GetGame()).HasGodMode(npc.GetEntityID(), gameGodModeType.Invulnerable) && record.GameplayTagsContains(n"Debuff") {
      return true;
    }
    record.ImmunityStats(stats);
    while i < ArraySize(stats) {
      if statsSystem.GetStatValue(Cast<StatsObjectID>(npc.GetEntityID()), stats[i].StatType()) > 0.0 {
        return true;
      }
      i += 1;
    }
    return false;
  }

  // Flat RAM cost (2026-11-28, design goal: no perk / cyberdeck reductions).
  public static func RamCost(game: GameInstance, base: Int32) -> Int32 {
    if base <= 0 || !IsDefined(GetPlayer(game)) {
      return 0;
    }
    return base;
  }

  // True when the shock damage would drop the target below 1 HP and it can be knocked out.
  // 1.2.4: the knockout is BaseStatusEffect.Unconscious (the vanilla non-lethal takedown result). 1.2.3's System
  // Collapse never dropped civilians (their AI has no System Collapse behaviour) and left them at ~0 HP running.
  private final func WouldKnockOut(npc: ref<ScriptedPuppet>, dmg: Float) -> Bool {
    let hp: Float;
    if dmg <= 0.0 {
      return false;
    }
    hp = GameInstance.GetStatPoolsSystem(npc.GetGame()).GetStatPoolValue(Cast<StatsObjectID>(npc.GetEntityID()), gamedataStatPoolType.Health, false);
    return hp - dmg < 1.0 && !npc.IsBoss() && !ForceStunShockSystem.IsImmune(npc, t"BaseStatusEffect.Unconscious");
  }

  // Silent damage. Returns true when the shock would have killed and knocked the target out instead.
  private final func DrainOrKnockOut(npc: ref<ScriptedPuppet>, dmg: Float) -> Bool {
    let game: GameInstance = npc.GetGame();
    let id: EntityID = npc.GetEntityID();
    let sid: StatsObjectID = Cast<StatsObjectID>(id);
    let pools: ref<StatPoolsSystem> = GameInstance.GetStatPoolsSystem(game);
    let ses: ref<StatusEffectSystem> = GameInstance.GetStatusEffectSystem(game);
    let hp: Float = pools.GetStatPoolValue(sid, gamedataStatPoolType.Health, false);
    ForceStunShockSettings.Log(game, "shock: HP " + FloatToString(hp) + " dmg " + FloatToString(dmg) + " boss " + ToString(npc.IsBoss()));
    if hp - dmg >= 1.0 {
      pools.RequestChangingStatPoolValue(sid, gamedataStatPoolType.Health, -dmg, null, false, false);
      return false;
    }
    // Would kill: knocked out (Unconscious), applied without an instigator (no damage history, no aggro, no crime).
    if this.WouldKnockOut(npc, dmg) {
      ForceStunShockSettings.Log(game, "shock would kill: Unconscious knockout");
      ses.ApplyStatusEffect(id, t"BaseStatusEffect.Unconscious");
      return true;
    }
    ForceStunShockSettings.Log(game, "shock would kill, boss or unconscious-immune: left at 1 HP");
    // Bosses and immune targets: leave them at 1 HP, never kill.
    if hp > 1.0 {
      pools.RequestChangingStatPoolValue(sid, gamedataStatPoolType.Health, 1.0 - hp, null, false, false);
    }
    return false;
  }

  public static func Affiliation(npc: ref<ScriptedPuppet>) -> gamedataAffiliation {
    let record: wref<Character_Record> = TweakDBInterface.GetCharacterRecord(npc.GetRecordID());
    if !IsDefined(record) || !IsDefined(record.Affiliation()) {
      return gamedataAffiliation.Unaffiliated;
    }
    return record.Affiliation().Type();
  }

  // 1.3.0: how a target's chrome takes the shock.
  //   1 prone: heavy exposed or scavenged chrome with no ICE (Maelstrom, Scavengers, their androids)
  //   0 normal
  //  -1 hardened: ICE / surge protection. Same factions as Cyberslop Quickhack Realism's faction ICE (Tyger Claws,
  //     Voodoo Boys, Arasaka, Militech, 6th Street, Kang Tao, Biotechnica) plus NetWatch, MaxTac, netrunners, bosses
  //  -2 little chrome to short out: Animals (Quickhack Realism's Short Circuit factor, x0.75)
  public static func Band(npc: ref<ScriptedPuppet>) -> Int32 {
    let n: ref<NPCPuppet> = npc as NPCPuppet;
    let name: String;
    if npc.IsBoss() || npc.IsNetrunnerPuppet() {
      return -1;
    }
    if IsDefined(n) {
      if Equals(n.GetNPCRarity(), gamedataNPCRarity.MaxTac) {
        return -1;
      }
      name = TDBID.ToStringDEBUG(npc.GetRecordID());
      if StrBeginsWith(name, "Character.maxtac_") || StrBeginsWith(name, "Character.prevention_maxtac_") || StrBeginsWith(name, "Character.q305_maxtac_") {
        return -1;
      }
    }
    switch ForceStunShockSystem.Affiliation(npc) {
      case gamedataAffiliation.Maelstrom:
      case gamedataAffiliation.MaelstromAndroid:
      case gamedataAffiliation.Scavengers:
      case gamedataAffiliation.ScavengersAndroid:
        return 1;
      case gamedataAffiliation.TygerClaws:
      case gamedataAffiliation.VoodooBoys:
      case gamedataAffiliation.Arasaka:
      case gamedataAffiliation.NetWatch:
      case gamedataAffiliation.Militech:
      case gamedataAffiliation.SixthStreet:
      case gamedataAffiliation.SixthStreetAndroid:
      case gamedataAffiliation.KangTao:
      case gamedataAffiliation.Biotechnica:
        return -1;
      case gamedataAffiliation.Animals:
        return -2;
    }
    return 0;
  }

  // Base damage x the target's band (Mod Settings percentages; Animals fixed x0.75).
  public static func ScaledDamage(npc: ref<ScriptedPuppet>, base: Int32, settings: ref<ForceStunShockSettings>) -> Int32 {
    let prone: Int32 = 150;
    let hardened: Int32 = 50;
    let mult: Float = 1.0;
    let band: Int32;
    if base <= 0 {
      return 0;
    }
    if IsDefined(settings) {
      if !settings.factionScaling {
        return base;
      }
      prone = settings.proneMult;
      hardened = settings.hardenedMult;
    }
    band = ForceStunShockSystem.Band(npc);
    if band == 1 {
      mult = Cast<Float>(prone) / 100.0;
    }
    if band == -1 {
      mult = Cast<Float>(hardened) / 100.0;
    }
    if band == -2 {
      mult = 0.75;
    }
    return Max(0, RoundF(Cast<Float>(base) * mult));
  }

  // Stun time: the normal duration, or the prone duration for prone targets.
  public static func StunSeconds(npc: ref<ScriptedPuppet>, settings: ref<ForceStunShockSettings>) -> Float {
    if !IsDefined(settings) {
      return ForceStunShockSystem.Band(npc) == 1 ? 10.0 : 4.6;
    }
    if settings.factionScaling && ForceStunShockSystem.Band(npc) == 1 {
      return MaxF(0.5, settings.proneStunDuration);
    }
    return MaxF(0.5, settings.stunDuration);
  }

  // Hold time for the area zap, read by the CET file (CET can't read script fields).
  public final func GetHoldTime() -> Float {
    let settings: ref<ForceStunShockSettings> = ForceStunShockSettings.Get(this.GetGameInstance());
    if !IsDefined(settings) {
      return 0.3;
    }
    return ClampF(settings.holdTime, 0.15, 1.0);
  }

  // Flat RAM. "" when paid (or free), else "noram:<cost>:<have>" with nothing taken.
  private final func PayRam(game: GameInstance, base: Int32) -> String {
    let ram: Int32 = ForceStunShockSystem.RamCost(game, base);
    let player: ref<PlayerPuppet>;
    let have: Float;
    if ram <= 0 {
      return "";
    }
    player = GetPlayer(game);
    have = GameInstance.GetStatPoolsSystem(game).GetStatPoolValue(Cast<StatsObjectID>(player.GetEntityID()), gamedataStatPoolType.Memory, false);
    if have < Cast<Float>(ram) {
      ForceStunShockSettings.Log(game, "result noram: have " + FloatToString(have) + ", cost " + IntToString(ram));
      return "noram:" + IntToString(ram) + ":" + IntToString(FloorF(have));
    }
    GameInstance.GetStatPoolsSystem(game).RequestChangingStatPoolValue(Cast<StatsObjectID>(player.GetEntityID()), gamedataStatPoolType.Memory, -Cast<Float>(ram), player, false, false);
    return "";
  }

  // One target: silent damage (or knockout), stun, electrified look. Result: "ko", "stun", "vanilla" (stunned
  // without Buttslinger) or "immune" (stun refused; damage and look still applied).
  private final func Zap(npc: ref<ScriptedPuppet>, baseDmg: Int32, settings: ref<ForceStunShockSettings>) -> String {
    let game: GameInstance = npc.GetGame();
    let ses: ref<StatusEffectSystem> = GameInstance.GetStatusEffectSystem(game);
    let id: EntityID = npc.GetEntityID();
    let stunSecs: Float = ForceStunShockSystem.StunSeconds(npc, settings);
    let dmg: Int32 = ForceStunShockSystem.ScaledDamage(npc, baseDmg, settings);
    let elecSecs: Float = 5.0;
    let look: ForceStunShockLook = ForceStunShockLook.Both;
    let exp: ForceStunShockExperimental = ForceStunShockExperimental.Off;
    let stunID: TweakDBID;
    let openingID: TweakDBID = TDBID.None();
    let result: String;
    let knockedOut: Bool = false;
    let humanoid: Bool;
    let cb: ref<ForceStunConvulseCallback>;
    if IsDefined(settings) {
      elecSecs = MaxF(0.0, settings.electrifiedDuration);
      look = settings.look;
      exp = settings.experimental;
    }
    ForceStunShockSettings.Log(game, "zap: " + TDBID.ToStringDEBUG(npc.GetRecordID()) + " band " + IntToString(ForceStunShockSystem.Band(npc)) + ", dmg " + IntToString(dmg) + " (base " + IntToString(baseDmg) + "), stun " + FloatToString(stunSecs) + " s");

    if dmg > 0 {
      knockedOut = this.DrainOrKnockOut(npc, Cast<Float>(dmg));
    }

    if knockedOut {
      result = "ko";
    } else {
      if IsDefined(TweakDBInterface.GetStatusEffectRecord(t"BaseStatusEffect.ActualStun")) {
        // Buttslinger Quickmelee: the Opening chains into ActualStun (grab prompt for Savage Sling), as in 1.1.
        openingID = t"BaseStatusEffect.Buttslinger_Opening";
        stunID = t"BaseStatusEffect.ActualStun";
        result = "stun";
      } else {
        stunID = t"BaseStatusEffect.Stun";
        result = "vanilla";
      }
      if ses.HasStatusEffect(id, stunID) {
        // Already stunned (the stun itself gives StunImmunity): refresh it to the full duration, and again once a
        // still-running Buttslinger Opening has re-applied ActualStun.
        ForceStunShockSystem.SetTimed(game, id, stunID, stunSecs, openingID);
      } else {
        if ForceStunShockSystem.IsImmune(npc, stunID) {
          result = "immune";
        } else {
          if TDBID.IsValid(openingID) {
            ses.ApplyStatusEffect(id, openingID);
          }
          ForceStunShockSystem.ApplyTimed(game, id, stunID, stunSecs, openingID);
        }
      }
    }

    ForceStunShockSettings.Log(game, "stun step: " + result + ", stun effect " + TDBID.ToStringDEBUG(stunID) + ", knocked out " + ToString(knockedOut));
    if elecSecs > 0.0 {
      if Equals(look, ForceStunShockLook.Arcs) || Equals(look, ForceStunShockLook.Both) {
        ForceStunShockSystem.ApplyTimed(game, id, t"BaseStatusEffect.ForceStunShockArcs", elecSecs, TDBID.None());
      }
      if Equals(look, ForceStunShockLook.Glitch) || Equals(look, ForceStunShockLook.Both) {
        ForceStunShockSystem.ApplyTimed(game, id, t"BaseStatusEffect.ForceStunShockGlitch", elecSecs, TDBID.None());
      }
      if !knockedOut && NotEquals(exp, ForceStunShockExperimental.Off) {
        ForceStunShockSystem.ApplyTimed(game, id, t"BaseStatusEffect.ForceStunChromeOffline", elecSecs, TDBID.None());
        humanoid = Equals(npc.GetNPCType(), gamedataNPCType.Human) || Equals(npc.GetNPCType(), gamedataNPCType.Android);
        if humanoid && Equals(exp, ForceStunShockExperimental.ConvulseAtOnce) {
          ForceStunShockSystem.ApplyTimed(game, id, t"BaseStatusEffect.ForceStunConvulse", elecSecs, TDBID.None());
        } else {
          if humanoid && Equals(exp, ForceStunShockExperimental.ConvulseAfterStun) && elecSecs - stunSecs >= 0.5 {
            cb = new ForceStunConvulseCallback();
            cb.game = game;
            cb.target = id;
            cb.seconds = elecSecs - stunSecs;
            GameInstance.GetDelaySystem(game).DelayCallback(cb, stunSecs, true);
          }
        }
      }
    }
    return result;
  }

  // Tap. Called from CET. Result: "ko", "stun", "vanilla" (stunned without Buttslinger), "immune" (stun refused,
  // nothing done, no RAM taken), "noram:<cost>:<have>" (nothing done) or "none".
  public final func Shock(targetObj: ref<GameObject>) -> String {
    let npc: ref<ScriptedPuppet> = targetObj as ScriptedPuppet;
    let game: GameInstance;
    let settings: ref<ForceStunShockSettings>;
    let ses: ref<StatusEffectSystem>;
    let id: EntityID;
    let base: Int32 = 20;
    let ramBase: Int32 = 4;
    let dmg: Int32;
    let preStun: TweakDBID;
    let pay: String;
    let result: String;
    if !IsDefined(npc) || !ScriptedPuppet.IsActive(npc) {
      ForceStunShockSettings.Log(GetGameInstance(), "press: no active ScriptedPuppet, result none");
      return "none";
    }
    game = npc.GetGame();
    ses = GameInstance.GetStatusEffectSystem(game);
    id = npc.GetEntityID();
    settings = ForceStunShockSettings.Get(game);
    if IsDefined(settings) {
      base = Max(0, settings.damage);
      ramBase = settings.ramCost;
    }
    dmg = ForceStunShockSystem.ScaledDamage(npc, base, settings);
    ForceStunShockSettings.Log(game, "tap: " + NameToString(npc.GetClassName()) + " " + TDBID.ToStringDEBUG(npc.GetRecordID()) + " type " + EnumValueToString("gamedataNPCType", Cast<Int64>(EnumInt(npc.GetNPCType()))) + ", base dmg " + IntToString(base) + ", ram " + IntToString(ramBase));

    // A press that stuns nobody does nothing and costs nothing: stun-immune (not already stunned, no knockout).
    preStun = IsDefined(TweakDBInterface.GetStatusEffectRecord(t"BaseStatusEffect.ActualStun")) ? t"BaseStatusEffect.ActualStun" : t"BaseStatusEffect.Stun";
    if !this.WouldKnockOut(npc, Cast<Float>(dmg)) && !ses.HasStatusEffect(id, preStun) && ForceStunShockSystem.IsImmune(npc, preStun) {
      ForceStunShockSettings.Log(game, "result immune: stun-immune, not stunned, no knockout; no RAM taken");
      return "immune";
    }
    // RAM: not enough = nothing happens.
    pay = this.PayRam(game, ramBase);
    if StrLen(pay) > 0 {
      return pay;
    }
    result = this.Zap(npc, base, settings);
    ForceStunShockSettings.Log(game, "result " + result);
    return result;
  }

  // Area zap: who gets hit besides the aimed target. Enemies only: hostile to V, or (not yet hostile) of the aimed
  // target's own faction. Never friends, companions, vendors, crowd / civilians or god-mode NPCs.
  private final func IsAreaTarget(npc: ref<ScriptedPuppet>, primary: ref<ScriptedPuppet>, player: ref<PlayerPuppet>) -> Bool {
    let game: GameInstance = npc.GetGame();
    let gods: ref<GodModeSystem> = GameInstance.GetGodModeSystem(game);
    let id: EntityID = npc.GetEntityID();
    let att: EAIAttitude;
    if !ScriptedPuppet.IsActive(npc) || npc.IsPlayerCompanion() || npc.IsVendor() {
      return false;
    }
    if gods.HasGodMode(id, gameGodModeType.Invulnerable) || gods.HasGodMode(id, gameGodModeType.Immortal) {
      return false;
    }
    att = GameObject.GetAttitudeTowards(npc, player);
    if Equals(att, EAIAttitude.AIA_Friendly) {
      return false;
    }
    if Equals(att, EAIAttitude.AIA_Hostile) {
      return true;
    }
    if npc.IsCrowd() || npc.IsCharacterCivilian() {
      return false;
    }
    return Equals(ForceStunShockSystem.Affiliation(npc), ForceStunShockSystem.Affiliation(primary));
  }

  // The aimed target first, then every area target within `radius` metres of it (vanilla chain-lightning search:
  // all NPCs out to target distance + radius from V, then the distance to the target). At most 24.
  private final func AreaTargets(primary: ref<ScriptedPuppet>, radius: Float, out targets: array<ref<ScriptedPuppet>>) -> Void {
    let game: GameInstance = primary.GetGame();
    let player: ref<PlayerPuppet> = GetPlayer(game);
    let center: Vector4 = primary.GetWorldPosition();
    let query: TargetSearchQuery;
    let parts: array<TS_TargetPartInfo>;
    let comp: ref<TargetingComponent>;
    let other: ref<ScriptedPuppet>;
    let count: Int32;
    let i: Int32 = 0;
    ArrayPush(targets, primary);
    if !IsDefined(player) || radius <= 0.0 {
      return;
    }
    query.testedSet = TargetingSet.Complete;
    query.searchFilter = TSF_NPC();
    query.maxDistance = Vector4.Distance(player.GetWorldPosition(), center) + radius;
    query.filterObjectByDistance = true;
    query.includeSecondaryTargets = false;
    query.ignoreInstigator = true;
    GameInstance.GetTargetingSystem(game).GetTargetParts(player, query, parts);
    count = ArraySize(parts);
    while i < count && ArraySize(targets) < 24 {
      comp = TS_TargetPartInfo.GetComponent(parts[i]);
      if IsDefined(comp) {
        other = comp.GetEntity() as ScriptedPuppet;
        if IsDefined(other) && !ArrayContains(targets, other) && Vector4.Distance(center, other.GetWorldPosition()) <= radius && this.IsAreaTarget(other, primary, player) {
          ArrayPush(targets, other);
        }
      }
      i += 1;
    }
  }

  // Hold. Called from CET. Zaps the aimed target and every enemy within the radius of it for one flat RAM cost.
  // Result: "area:<targets>:<knocked out>", "noram:<cost>:<have>" (nothing done) or "none".
  public final func ShockArea(targetObj: ref<GameObject>) -> String {
    let npc: ref<ScriptedPuppet> = targetObj as ScriptedPuppet;
    let game: GameInstance;
    let settings: ref<ForceStunShockSettings>;
    let targets: array<ref<ScriptedPuppet>>;
    let base: Int32 = 100;
    let ramBase: Int32 = 15;
    let radius: Float = 7.0;
    let pay: String;
    let count: Int32;
    let kos: Int32 = 0;
    let i: Int32 = 0;
    if !IsDefined(npc) || !ScriptedPuppet.IsActive(npc) {
      ForceStunShockSettings.Log(GetGameInstance(), "hold: no active ScriptedPuppet, result none");
      return "none";
    }
    game = npc.GetGame();
    settings = ForceStunShockSettings.Get(game);
    if IsDefined(settings) {
      base = Max(0, settings.areaDamage);
      ramBase = settings.areaRamCost;
      radius = MaxF(0.0, settings.areaRadius);
    }
    pay = this.PayRam(game, ramBase);
    if StrLen(pay) > 0 {
      return pay;
    }
    this.AreaTargets(npc, radius, targets);
    count = ArraySize(targets);
    ForceStunShockSettings.Log(game, "hold: area zap around " + TDBID.ToStringDEBUG(npc.GetRecordID()) + ", radius " + FloatToString(radius) + " m, base dmg " + IntToString(base) + ", ram " + IntToString(ramBase) + ", targets " + IntToString(count));
    while i < count {
      if Equals(this.Zap(targets[i], base, settings), "ko") {
        kos += 1;
      }
      i += 1;
    }
    ForceStunShockSettings.Log(game, "result area: " + IntToString(count) + " targets, " + IntToString(kos) + " knocked out");
    return "area:" + IntToString(count) + ":" + IntToString(kos);
  }
}

