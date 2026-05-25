/*
 *  =============================================================
 *  EAttach System (Filterscript Version)
 *  =============================================================
 *  Author: OnePlace Studio
 *  Description: A standalone filterscript for managing and 
 *               interacting with static animation attach points.
 *  =============================================================
 */

#define FILTERSCRIPT

#include <a_samp>
#include <a_mysql>
#include <streamer>
#include <sscanf2>
#include <zcmd>


#define MYSQL_HOST          "127.0.0.1"
#define MYSQL_USER          "root"
#define MYSQL_PASS          ""
#define MYSQL_DB            "server"

#if !defined IsPlayerAdminEx
#define IsPlayerAdminEx(%0) IsPlayerAdmin(%0)
#endif

#if !defined COLOR_SYNTAX
#define COLOR_SYNTAX        0xFFC0CBFF // Pink / Light Red
#endif

#if !defined MY_SERVER_COLOR
#define MY_SERVER_COLOR     0x33CCFFFF // Light Blue
#endif

#if !defined COLOR_GREY2
#define COLOR_GREY2         0xAFAFAFFF // Light Grey
#endif


enum
{
    DIALOG_EATTACH = 32700,
    DIALOG_EATTACH_MANUAL
};

#define MAX_EATTACH 200

enum E_ATTACH_DATA
{
    eID,
    Float:eX,
    Float:eY,
    Float:eZ,
    Float:eA,
    eAnimLib[32],
    eAnimName[32],
    eOccupied,
    Text3D:eLabel,
    eEnabled
};
new EAttach[MAX_EATTACH][E_ATTACH_DATA];


#if !defined connectionID
new connectionID;
#endif


public OnFilterScriptInit()
{
    printf("\n------------------------------------------------");
    printf("  [EAttach] System Filterscript Loading...      ");
    printf("------------------------------------------------\n");

    
    if(connectionID == 0)
    {
        connectionID = mysql_connect(MYSQL_HOST, MYSQL_USER, MYSQL_PASS, MYSQL_DB);
        if(mysql_errno(connectionID) != 0)
        {
            printf("[EAttach ERROR] Failed to connect to MySQL database.");
        }
        else
        {
            printf("[EAttach] Standalone database connection established.");
        }
    }

    new queryEA[512];
    format(queryEA, sizeof(queryEA),
    "CREATE TABLE IF NOT EXISTS `eattach` (\
    `ID` INT AUTO_INCREMENT PRIMARY KEY,\
    `PosX` FLOAT,\
    `PosY` FLOAT,\
    `PosZ` FLOAT,\
    `PosA` FLOAT,\
    `AnimLib` VARCHAR(32),\
    `AnimName` VARCHAR(32)\
    ) ENGINE=InnoDB;");
    mysql_tquery(connectionID, queryEA);

    mysql_tquery(connectionID, "SELECT * FROM `eattach`", "EA_OnLoad", "");
    return 1;
}

public OnFilterScriptExit()
{
    
    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] != 0)
        {
            if(IsValidDynamic3DTextLabel(EAttach[i][eLabel]))
            {
                DestroyDynamic3DTextLabel(EAttach[i][eLabel]);
            }
        }
    }

    
    if(connectionID != 0)
    {
        mysql_close(connectionID);
        connectionID = 0;
    }

    printf("\n------------------------------------------------");
    printf("  [EAttach] System Filterscript Unloaded.       ");
    printf("------------------------------------------------\n");
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    #pragma unused reason
    new id = GetPVarInt(playerid, "EA_ID");

    if(id != -1 && id < MAX_EATTACH)
    {
        EAttach[id][eOccupied] = INVALID_PLAYER_ID;
    }
    return 1;
}

public OnPlayerKeyStateChange(playerid, newkeys, oldkeys)
{
    if((newkeys & KEY_WALK) && !(oldkeys & KEY_WALK))
    {
        EA_Handle(playerid);
    }
    return 1;
}

public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    if(dialogid == DIALOG_EATTACH)
    {
        if(!response) return 1;

        new i = GetPVarInt(playerid, "ecea");
        if(i == -1 || i >= MAX_EATTACH) return 1;

        switch(listitem)
        {
            case 0: // Enable / Disable Toggle
            {
                EAttach[i][eEnabled] = !EAttach[i][eEnabled];
                
                
                if(IsValidDynamic3DTextLabel(EAttach[i][eLabel]))
                    DestroyDynamic3DTextLabel(EAttach[i][eLabel]);

                if(EAttach[i][eEnabled])
                {
                    EAttach[i][eLabel] = CreateDynamic3DTextLabel("{00FF00}[ALT]\n{FFFFFF}Press ALT", -1, EAttach[i][eX], EAttach[i][eY], EAttach[i][eZ] + 0.1, 2.0, .testlos = 1);
                    SendClientMessage(playerid, -1, "EAttach point enabled.");
                }
                else
                {
                    EAttach[i][eLabel] = CreateDynamic3DTextLabel("{FF0000}[DISABLED]\n{FFFFFF}Under Maintenance", -1, EAttach[i][eX], EAttach[i][eY], EAttach[i][eZ] + 0.1, 2.0, .testlos = 1);
                    SendClientMessage(playerid, -1, "EAttach point disabled.");
                    
                   
                    if(EAttach[i][eOccupied] != INVALID_PLAYER_ID)
                    {
                        new targetPlayer = EAttach[i][eOccupied];
                        ClearAnimations(targetPlayer);
                        SetPlayerSpecialAction(targetPlayer, SPECIAL_ACTION_NONE);
                        SetPVarInt(targetPlayer, "EA_Attached", 0);
                        SetPVarInt(targetPlayer, "EA_ID", -1);
                        EAttach[i][eOccupied] = INVALID_PLAYER_ID;
                        SendClientMessage(targetPlayer, -1, "The place you were using was disabled by an administrator.");
                    }
                }
                return 1;
            }

            case 1:
            {
                format(EAttach[i][eAnimLib], 32, "ped");
                format(EAttach[i][eAnimName], 32, "SEAT_down");
            }

            case 2:
            {
                format(EAttach[i][eAnimLib], 32, "DANCING");
                format(EAttach[i][eAnimName], 32, "DAN_Down_A");
            }

            case 3:
            {
                format(EAttach[i][eAnimLib], 32, "FOOD");
                format(EAttach[i][eAnimName], 32, "EAT_Burger");
            }

            case 4:
            {
                ShowPlayerDialog(playerid, DIALOG_EATTACH_MANUAL, DIALOG_STYLE_INPUT,
                    "Custom Animation",
                    "Enter animation in format:\nLib,Name\n\nExample:\nPED,SEAT_idle",
                    "Set", "Back");
                return 1;
            }
        }

        new query[256];
        format(query, sizeof(query),
        "UPDATE eattach SET AnimLib='%s', AnimName='%s' WHERE ID=%d",
        EAttach[i][eAnimLib],
        EAttach[i][eAnimName],
        EAttach[i][eID]);

        mysql_tquery(connectionID, query);
        SendClientMessage(playerid, -1, "EAttach animation updated.");
        return 1;
    }

    if(dialogid == DIALOG_EATTACH_MANUAL)
    {
        if(!response)
        {
           
            new i = GetPVarInt(playerid, "ecea");
            if(i != -1 && i < MAX_EATTACH)
            {
                new dialogContent[256];
                format(dialogContent, sizeof(dialogContent), 
                    "Status: %s\nSet Animation: Sit\nSet Animation: Dance\nReset Animation\nCustom Animation", 
                    EAttach[i][eEnabled] ? ("{00FF00}Enabled{FFFFFF}") : ("{FF0000}Disabled{FFFFFF}"));

                ShowPlayerDialog(playerid, DIALOG_EATTACH, DIALOG_STYLE_LIST,
                    "Edit EAttach",
                    dialogContent,
                    "Select", "Close");
            }
            return 1;
        }

        new i = GetPVarInt(playerid, "ecea");
        if(i == -1 || i >= MAX_EATTACH) return 1;

        new lib[32], anim[32];

        if(sscanf(inputtext, "p<,>s[32]s[32]", lib, anim))
        {
            SendClientMessage(playerid, -1, "Format: Lib,AnimName");
            
            ShowPlayerDialog(playerid, DIALOG_EATTACH_MANUAL, DIALOG_STYLE_INPUT,
                "Custom Animation",
                "Enter animation in format:\nLib,Name\n\nExample:\nPED,SEAT_idle",
                "Set", "Back");
            return 1;
        }

        format(EAttach[i][eAnimLib], 32, "%s", lib);
        format(EAttach[i][eAnimName], 32, "%s", anim);

        new query[256];
        format(query, sizeof(query),
        "UPDATE eattach SET AnimLib='%s', AnimName='%s' WHERE ID=%d",
        lib, anim, EAttach[i][eID]);

        mysql_tquery(connectionID, query);

        SendClientMessage(playerid, -1, "Custom animation saved.");
        return 1;
    }
    return 0;
}


stock GetFreeEAttachID()
{
    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] == 0)
            return i;
    }
    return -1;
}

stock GetNearbyEAttach(playerid, Float:range = 2.0)
{
    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] == 0) continue;

        if(IsPlayerInRangeOfPoint(playerid, range,
            EAttach[i][eX],
            EAttach[i][eY],
            EAttach[i][eZ]))
        {
            return i;
        }
    }
    return -1;
}

forward EA_OnLoad();
public EA_OnLoad()
{
    new rows = cache_num_rows();

    for(new i = 0; i < rows; i++)
    {
        if(i >= MAX_EATTACH) break;

        EAttach[i][eID] = cache_get_field_content_int(i, "ID");

        EAttach[i][eX] = cache_get_field_content_float(i, "PosX");
        EAttach[i][eY] = cache_get_field_content_float(i, "PosY");
        EAttach[i][eZ] = cache_get_field_content_float(i, "PosZ");
        EAttach[i][eA] = cache_get_field_content_float(i, "PosA");

        cache_get_field_content(i, "AnimLib", EAttach[i][eAnimLib], connectionID, 32);
        cache_get_field_content(i, "AnimName", EAttach[i][eAnimName], connectionID, 32);

        EAttach[i][eOccupied] = INVALID_PLAYER_ID;
        EAttach[i][eEnabled] = 1; 

        EAttach[i][eLabel] = CreateDynamic3DTextLabel("{00FF00}[ALT]\n{FFFFFF}Press ALT", -1, EAttach[i][eX], EAttach[i][eY], EAttach[i][eZ] + 0.1, 2.0, .testlos = 1);
    }

    printf("[EAttach] Loaded %d attach points.", rows);
    return 1;
}

forward EA_OnCreated(id);
public EA_OnCreated(id)
{
    if(id < 0 || id >= MAX_EATTACH) return 1;

    EAttach[id][eID] = cache_insert_id();
    EAttach[id][eOccupied] = INVALID_PLAYER_ID;
    EAttach[id][eEnabled] = 1;

    EAttach[id][eLabel] = CreateDynamic3DTextLabel("{00FF00}[ALT]\n{FFFFFF}Press ALT", -1, EAttach[id][eX], EAttach[id][eY], EAttach[id][eZ] + 0.1, 2.0, .testlos = 1);
    return 1;
}

stock EA_Handle(playerid)
{
    
    if(GetPVarInt(playerid, "EA_Attached"))
    {
        new id = GetPVarInt(playerid, "EA_ID");

        ClearAnimations(playerid);
        SetPlayerSpecialAction(playerid, SPECIAL_ACTION_NONE);

        if(id != -1 && id < MAX_EATTACH)
        {
            EAttach[id][eOccupied] = INVALID_PLAYER_ID;
        }

        SetPVarInt(playerid, "EA_Attached", 0);
        SetPVarInt(playerid, "EA_ID", -1);
        return 1;
    }

    
    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] == 0) continue;
        if(!EAttach[i][eEnabled]) continue; 

        if(IsPlayerInRangeOfPoint(playerid, 0.3,
            EAttach[i][eX],
            EAttach[i][eY],
            EAttach[i][eZ]))
        {
            if(EAttach[i][eOccupied] != INVALID_PLAYER_ID)
            {
                SendClientMessage(playerid, -1, "Place occupied.");
                return 1;
            }

            
            SetPlayerPos(playerid, EAttach[i][eX], EAttach[i][eY], EAttach[i][eZ]);
            SetPlayerFacingAngle(playerid, EAttach[i][eA]);

            ApplyAnimation(playerid,
                EAttach[i][eAnimLib],
                EAttach[i][eAnimName],
                4.0,
                0, 
                0,
                0,
                1, 
                0
            );

            EAttach[i][eOccupied] = playerid;

            SetPVarInt(playerid, "EA_Attached", 1);
            SetPVarInt(playerid, "EA_ID", i);
            return 1;
        }
    }
    return 1;
}


CMD:cea(playerid, params[])
{
    #pragma unused params
    if(!IsPlayerAdminEx(playerid))
        return SendClientMessage(playerid, -1, "No permission.");

    SetPVarInt(playerid, "EA_Create", 1);
    SendClientMessage(playerid, -1, "Stand/sit properly then use /ccea");
    return 1;
}

CMD:ccea(playerid, params[])
{
    #pragma unused params
    if(!GetPVarInt(playerid, "EA_Create"))
        return SendClientMessage(playerid, -1, "Use /cea first.");

    new id = GetFreeEAttachID();
    if(id == -1) return SendClientMessage(playerid, -1, "No slots.");

    new Float:x, Float:y, Float:z, Float:a;
    GetPlayerPos(playerid, x, y, z);
    GetPlayerFacingAngle(playerid, a);

    EAttach[id][eX] = x;
    EAttach[id][eY] = y;
    EAttach[id][eZ] = z;
    EAttach[id][eA] = a;

    format(EAttach[id][eAnimLib], 32, "FOOD");
    format(EAttach[id][eAnimName], 32, "EAT_Burger");

    new query[256];
    format(query, sizeof(query),
    "INSERT INTO `eattach` (`PosX`,`PosY`,`PosZ`,`PosA`,`AnimLib`,`AnimName`) VALUES (%f,%f,%f,%f,'%s','%s')",
    x, y, z, a, EAttach[id][eAnimLib], EAttach[id][eAnimName]);

    mysql_tquery(connectionID, query, "EA_OnCreated", "d", id);

    DeletePVar(playerid, "EA_Create");
    SendClientMessage(playerid, -1, "EAttach created.");
    return 1;
}

CMD:ecea(playerid, params[])
{
    if(!IsPlayerAdminEx(playerid))
        return SendClientMessage(playerid, -1, "No permission.");

    new id;
    if(sscanf(params, "d", id))
        return SendClientMessage(playerid, -1, "Usage: /ecea [id]");

    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] == id)
        {
            SetPVarInt(playerid, "ecea", i);

            new dialogContent[256];
            format(dialogContent, sizeof(dialogContent), 
                "Status: %s\nSet Animation: Sit\nSet Animation: Dance\nReset Animation\nCustom Animation", 
                EAttach[i][eEnabled] ? ("{00FF00}Enabled{FFFFFF}") : ("{FF0000}Disabled{FFFFFF}"));

            ShowPlayerDialog(playerid, DIALOG_EATTACH, DIALOG_STYLE_LIST,
                "Edit EAttach",
                dialogContent,
                "Select", "Close");
            return 1;
        }
    }

    return SendClientMessage(playerid, -1, "Invalid ID.");
}

CMD:rcea(playerid, params[])
{
    if(!IsPlayerAdminEx(playerid))
        return SendClientMessage(playerid, -1, "No permission.");

    new id;
    if(sscanf(params, "d", id))
        return SendClientMessage(playerid, -1, "Usage: /rcea [id]");

    for(new i = 0; i < MAX_EATTACH; i++)
    {
        if(EAttach[i][eID] == id)
        {
            new query[128];
            format(query, sizeof(query), "DELETE FROM eattach WHERE ID=%d", id);
            mysql_tquery(connectionID, query);

            if(IsValidDynamic3DTextLabel(EAttach[i][eLabel]))
                DestroyDynamic3DTextLabel(EAttach[i][eLabel]);

            EAttach[i][eID] = 0;
            SendClientMessage(playerid, -1, "EAttach removed.");
            return 1;
        }
    }

    return SendClientMessage(playerid, -1, "Invalid ID.");
}

CMD:nearest(playerid, params[])
{
    // #pragma unused params
    new id;

    if(!IsPlayerAdminEx(playerid))
    {
        return SendClientMessage(playerid, COLOR_SYNTAX, "You are not authorized to use this command.");
    }

    SendClientMessage(playerid, MY_SERVER_COLOR, "Nearest Items:");
    if((id = GetNearbyEAttach(playerid)) >= 0)
    {
        new str[128];
        format(str, sizeof(str), "You are in range of eattach ID %i", EAttach[id][eID]);
        SendClientMessage(playerid, COLOR_GREY2, str);
    }
    return 1;
}
