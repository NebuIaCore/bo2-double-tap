// Black Ops 2's Double Tap (Double Tap Root Beer II) in place of Black Ops 7's.
//
// Black Ops 7: 20% less time between shots, nothing else.
// Black Ops 2: 25% less time between shots, and every shot is two bullets for the ammo of one.
//
// The second bullet: every bullet that hits does its damage twice, shotguns on every pellet. What one sees of it is a bullet of its own
// beside the first: tracer, hole or blood, but no damage and no ammo. Shotguns draw enough holes as it is.
// Rockets, grenades, knives, traps and scorestreaks fire no bullets and stay as they are, as in Black Ops 2.
// Black Ops 7's own Double Tap augments keep working on top.

#using scripts\common\callbacks;
#using scripts\common\trace;
#using scripts\common\utility;
#using scripts\common\values;
#using scripts\common\weapon;

function autoexec bo2_dt_init()
{
    // Time between shots in percent. Lower is faster, 100 is a gun without the perk.
    level.bo2_dt_fire_time = 75;            // Black Ops 7: 80
    level.bo2_dt_fire_time_augment = 66;    // with the Double Time augment. Black Ops 7: 70, the same step faster than its base

    // How far the second bullet strays from the first, in degrees: down the sights, from the hip
    level.bo2_dt_stray_ads = 0.3;
    level.bo2_dt_stray_hip = 1.2;
    level.bo2_dt_quiet = 1;                 // 1: the second bullet makes no sound of its own

    level callback::add( "zm_perk_obtained", &bo2_dt_obtained );
    level callback::add( "zm_perk_lost", &bo2_dt_lost );
    level callback::add( "on_zombie_ai_damaged", &bo2_dt_points );
}

// self = the player
function bo2_dt_obtained( params )
{
    self endon( #"death_or_disconnect" );

    if ( params.var_ffc1674def575bfa != "specialty_d_mod" )
    {
        return;
    }

    bo2_dt_hook();

    // The game sets its own fire rate on this same callback, so ours comes a frame later.
    waitframe();

    if ( !self bo2_dt_has() )
    {
        return;
    }

    // Under the game's own name for it: the game then clears it by itself when the perk is lost.
    if ( istrue( self utility::callsharedfunc( #"zombie", #"player_has_augment", #"d_mod_double_time" ) ) )
    {
        self val::set( "d_mod_augments", "fire_time_scale", level.bo2_dt_fire_time_augment );
    }
    else
    {
        self val::set( "d_mod_augments", "fire_time_scale", level.bo2_dt_fire_time );
    }

    // Only with our damage function in place: it keeps the visible bullet harmless
    if ( isdefined( level.bo2_dt_hooked ) )
    {
        self thread bo2_dt_second_bullets();
    }

    // Once a match: the machine still shows Black Ops 7's text.
    if ( !isdefined( self.bo2_dt_told ) )
    {
        self.bo2_dt_told = 1;

        if ( isdefined( level.bo2_dt_hooked ) )
        {
            self iprintln( "Double Tap II: two bullets per shot, faster fire" );
        }
        else
        {
            self iprintln( "Double Tap II: faster fire only, this game version has no damage hook" );
        }
    }
}

// self = the player
function bo2_dt_lost( params )
{
    if ( params.var_ffc1674def575bfa == "specialty_d_mod" )
    {
        self notify( "bo2_dt_second_end" );
        self val::reset( "d_mod_augments", "fire_time_scale" );
    }
}

// Puts our functions into the game's own damage steps, once, when the first player drinks the perk.
function bo2_dt_hook()
{
    if ( isdefined( level.bo2_dt_hooked ) || !utility::issharedfuncdefined( #"zombie_utils", #"registerdamagecallback" ) )
    {
        return;
    }

    level.bo2_dt_hooked = 1;

    // The engine plays a script bullet's gun sound on the thing it is told to: this one stands where nobody hears it.
    level.bo2_dt_far = spawn( "script_origin", ( 0, 0, -30000 ) );

    // First in the list: the functions after it (ice kills, the fog task) ask whether this hit kills and have to see both bullets.
    if ( isarray( level.var_f3f3b4d926db02c7 ) )
    {
        arrayinsert( level.var_f3f3b4d926db02c7, &bo2_dt_damage, 0 );
    }
    else
    {
        level utility::callsharedfunc( #"zombie_utils", #"registerdamagecallback", &bo2_dt_damage );
    }

    // Hives, cocoons and webbed doors have health of their own and never ask that list. They ask this function.
    if ( utility::issharedfuncdefined( #"zombie", #"hash_8a860cb98efd603a" ) )
    {
        level.bo2_dt_part_scale = utility::getsharedfunc( #"zombie", #"hash_8a860cb98efd603a" );
        utility::registersharedfunc( #"zombie", #"hash_8a860cb98efd603a", &bo2_dt_part_damage );
    }
}

// self = the player
function bo2_dt_has()
{
    return istrue( self utility::callsharedfunc( #"loot_perks", #"hash_2041bc8577e77110", "specialty_d_mod" ) );
}

// A gun in the player's hands. Not a turret, a scorestreak or a thrown thing.
function bo2_dt_is_gun( weapon )
{
    return ( weapon.inventorytype == "primary" || weapon.inventorytype == "altmode" ) && weapon.classname != "turret" && !weapon::iskillstreakweapon( weapon );
}

// FuzMenu has a Double Tap 2.0 switch of its own: never both
function bo2_dt_fuzmenu()
{
    return isdefined( level.zmm_cl ) && istrue( level.zmm_cl[ "cl_dtap" ] );
}

// A bullet from a gun in the hands of a player who has the perk
function bo2_dt_is_shot( dmg )
{
    if ( !isplayer( dmg.eattacker ) || !isdefined( dmg.objweapon ) || !isdefined( dmg.smeansofdeath ) || !utility::isbulletdamage( dmg.smeansofdeath ) || !bo2_dt_is_gun( dmg.objweapon ) )
    {
        return 0;
    }

    // var_d33b5d20cf3b0e9b: damage a script has fixed to an exact amount
    if ( istrue( dmg.var_d33b5d20cf3b0e9b ) || bo2_dt_fuzmenu() )
    {
        return 0;
    }

    return dmg.eattacker bo2_dt_has();
}

// One of our visible bullets: it belongs to nobody and has been fired just now
function bo2_dt_is_visible_bullet( dmg )
{
    if ( !isdefined( level.bo2_dt_fired ) || gettime() - level.bo2_dt_fired > 1000 || !isdefined( dmg.objweapon ) || !isdefined( dmg.smeansofdeath ) || !utility::isbulletdamage( dmg.smeansofdeath ) )
    {
        return 0;
    }

    return !isdefined( dmg.eattacker ) || isdefined( dmg.eattacker.classname ) && dmg.eattacker.classname == "worldspawn";
}

// self = the zombie. Returns the damage of the hit.
function bo2_dt_damage( dmg )
{
    if ( bo2_dt_is_visible_bullet( dmg ) )
    {
        // Nobody's: else Frost Blast shatters a frozen zombie for it. The game notes every hit as the zombie's last one, which the
        // Double Impact augment asks for: bo2_dt_points puts the player's hit back.
        dmg.bo2_dt_nobody = 1;
        dmg.bo2_dt_last = self.last_dmg_struct;
        dmg.eattacker = undefined;
        return 0;
    }

    // An instant kill can be a huge number already. Twice that would not fit in an int.
    if ( dmg.idamage <= 0 || dmg.idamage >= 1000000000 || !bo2_dt_is_shot( dmg ) )
    {
        return dmg.idamage;
    }

    dmg.bo2_dt = dmg.idamage * 2;

    // The most one hit may take from a boss, as a share of its health. Two bullets are two hits.
    // Weyward has a limit per hit of its own on top, and that one stays.
    if ( isdefined( dmg.var_ff33243f5be1fe3b ) && dmg.var_ff33243f5be1fe3b > 0 )
    {
        dmg.var_ff33243f5be1fe3b = dmg.var_ff33243f5be1fe3b * 2;
    }

    return dmg.bo2_dt;
}

// self = a part with health of its own, or a zombie: those have had their second bullet in bo2_dt_damage
function bo2_dt_part_damage( dmg )
{
    if ( bo2_dt_is_visible_bullet( dmg ) )
    {
        return 0;
    }

    damage = self [[ level.bo2_dt_part_scale ]]( dmg );

    if ( isent( self ) && isagent( self ) || damage >= 1000000000 || !bo2_dt_is_shot( dmg ) )
    {
        return damage;
    }

    return damage * 2;
}

// self = the zombie. Only where the classic points are on: they pay 10 for every hit that does not kill, so the second bullet pays 10 as well.
// The conditions are those of the game's own payment (zombie_mode_modifiers).
function bo2_dt_points( dmg )
{
    if ( isdefined( dmg.bo2_dt_nobody ) )
    {
        self.last_dmg_struct = dmg.bo2_dt_last;
        return;
    }

    if ( !isdefined( dmg.bo2_dt ) || !utility::issharedfuncdefined( #"points", #"zm_give_points_override" ) )
    {
        return;
    }

    // Insta-Kill, or an augment that finishes the zombie off: they set the damage to exactly its health, and the first bullet did it
    if ( istrue( self.killondamage ) || dmg.idamage == self.health && dmg.idamage != dmg.bo2_dt )
    {
        return;
    }

    // the first bullet alone kills: the second one hits nothing
    if ( !isalive( self ) || !isalive( dmg.eattacker ) || dmg.idamage <= 0 || dmg.idamage / 2 >= self.health )
    {
        return;
    }

    if ( !isdefined( self.aicategory ) || self.aicategory != "normal" || !isdefined( self.kiastring ) || istrue( self.var_698cf8d8d4a8cbb9 ) || istrue( self.var_183f4d5d5cc70f29 ) )
    {
        return;
    }

    if ( isdefined( self.var_f8128ec93742e435 ) && self.var_f8128ec93742e435 - dmg.idamage / 2 > self.maxhealth )
    {
        return;
    }

    // targets of a mission pay on their own
    if ( self.kiastring == #"zombie_kia_mission_kill" || self.kiastring == #"zombie_kia_mission_kill_special" || self.kiastring == #"zombie_kia_mission_kill_elite" || self.kiastring == #"hash_2a7922a73e6eb69" )
    {
        return;
    }

    if ( !istrue( self val::get( "allow_give_point" ) ) || istrue( self val::get( "damageshield" ) ) )
    {
        return;
    }

    level utility::callsharedfunc( #"points", #"zm_give_points_override", dmg.eattacker, 10, #"hash_e617e3c7e6a21a01", undefined );
}

// self = the player, as long as he has the perk
function bo2_dt_second_bullets()
{
    self notify( "bo2_dt_second_end" );
    self endon( "bo2_dt_second_end" );
    self endon( #"death_or_disconnect" );

    while ( true )
    {
        self waittill( #"weapon_fired", weapon, origin, angles );

        if ( isdefined( weapon ) && isdefined( origin ) && isdefined( angles ) && bo2_dt_is_gun( weapon ) && weapontype( weapon ) == "bullet" && weapon.classname != "spread" && !bo2_dt_fuzmenu() )
        {
            self bo2_dt_second_bullet( weapon, origin, angles );
        }
    }
}

// self = the player. A bullet that belongs to nobody: the engine leaves out the shooter when it draws a bullet of his, and draws this one for all.
// It may only meet walls and zombies, so its way is looked at first.
function bo2_dt_second_bullet( weapon, origin, angles )
{
    self.bo2_dt_ads = self playerads();
    self.bo2_dt_stray = level.bo2_dt_stray_hip;

    if ( self.bo2_dt_ads > 0.5 )
    {
        self.bo2_dt_stray = level.bo2_dt_stray_ads;
    }

    self.bo2_dt_dir = anglestoforward( angles + ( randomfloatrange( 0 - self.bo2_dt_stray, self.bo2_dt_stray ), randomfloatrange( 0 - self.bo2_dt_stray, self.bo2_dt_stray ), 0 ) );
    self.bo2_dt_end = origin + self.bo2_dt_dir * 8000;

    if ( !self bo2_dt_way_is_free( weapon, origin ) )
    {
        return;
    }

    self.bo2_dt_end = self.bo2_dt_trace[ "position" ];
    self.bo2_dt_len = distance( origin, self.bo2_dt_end );

    // it starts in front of the shooter, never inside him
    if ( self.bo2_dt_len < 64 )
    {
        return;
    }

    self.bo2_dt_start = origin + self.bo2_dt_dir * 48;

    // From the hip it comes from the gun, a little beside the way looked at
    if ( self.bo2_dt_len > 160 && self.bo2_dt_ads < 0.5 )
    {
        self.bo2_dt_start = self.bo2_dt_start + anglestoright( angles ) * 6 - anglestoup( angles ) * 6;

        if ( !self bo2_dt_way_is_free( weapon, self.bo2_dt_start ) )
        {
            return;
        }
    }

    self.bo2_dt_sound_at = undefined;

    if ( level.bo2_dt_quiet )
    {
        self.bo2_dt_sound_at = level.bo2_dt_far;
    }

    level.bo2_dt_fired = gettime();
    magicbullet( weapon, self.bo2_dt_start, self.bo2_dt_end, undefined, self.bo2_dt_sound_at, 0 );
}

// self = the player. Nothing but a wall, the sky or a zombie between here and self.bo2_dt_end, by the game's own rule for bullets.
// No teammate, and nothing that takes damage from anybody.
function bo2_dt_way_is_free( weapon, from )
{
    self.bo2_dt_trace = trace::ray_trace( from, self.bo2_dt_end, self, trace::create_default_contents( 0 ), undefined, undefined, 1 );

    if ( self.bo2_dt_trace[ "fraction" ] >= 1 || self.bo2_dt_trace[ "hittype" ] == "hittype_world" )
    {
        return 1;
    }

    // bo2_dt_damage makes the hit on a zombie harmless. A gun that burns or stuns does that before it is asked: only the player's own bullets then.
    self.bo2_dt_met = self.bo2_dt_trace[ "entity" ];
    return isdefined( self.bo2_dt_met ) && isai( self.bo2_dt_met ) && isalive( self.bo2_dt_met ) && !bo2_dt_burns( weapon );
}

function bo2_dt_burns( weapon )
{
    if ( !isdefined( level.weaponmetadata ) || !isdefined( weapon.var_1616e6fbba9a722d ) || !isdefined( level.weaponmetadata[ weapon.var_1616e6fbba9a722d ] ) )
    {
        return 0;
    }

    return isdefined( level.weaponmetadata[ weapon.var_1616e6fbba9a722d ].statuseffecttype ) && level.weaponmetadata[ weapon.var_1616e6fbba9a722d ].statuseffecttype != "none";
}
