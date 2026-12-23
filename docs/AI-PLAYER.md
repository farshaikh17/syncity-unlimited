# An AI that plays the city

An AI program such as Claude can play the city that is open in the game, while you watch. It is off until you switch it on, every time.

## For players

**The first time**
1. Install the Claude app for Windows from claude.ai/download and sign in.
2. In the game's menu press **AI Player**, then **Add the game to Claude**. Claude opens and asks: press **Install**.

**Every time**
1. In the menu press **AI Player** and switch it on.
2. Go into a city.
3. Write in the Claude app: *Play my Syncity city*.

A sign at the top of the screen says what the AI is doing. **Stop the AI** ends it at once.

Good to know:
- The AI has the same tools, prices and limits as you. It can't use cheats.
- Before its first change the game saves a copy, "*your city* (before the AI)". You find it under Load City.
- Only programs on this computer can connect. Through the game they can play and look, and nothing else.
- What the AI sees of your city (numbers, maps, pictures of the game window) goes to the company that runs the AI, and playing counts against your plan's limit there.

**Other AI programs** that can use MCP servers work too: press **Files for other AI programs** and read `README.txt` there. They need Node.js.

## For builders

```
AI program  --stdio, MCP-->  mcp/bridge/index.js  --HTTP on 127.0.0.1-->  AiServer  -->  AiPlayer / AiTools  -->  CommandBus
```

| File | What it does |
|---|---|
| `mcp/ai_tools.json` | The only list of tools: names, descriptions, fields. Read by the bridge and the game. |
| `mcp/bridge/index.js` | The MCP server the AI program starts. No packages. Speaks MCP 2026-07-28 and the older versions with `initialize`. |
| `mcp/ai_server.gd` | The local address, with its safety checks. |
| `mcp/ai_player.gd` | On and off, the sign, the copy of the city, and the tools for time, speed and pictures. |
| `mcp/ai_tools.gd` | All other tools. Every change goes through `CommandBus`. |
| `mcp/ai_setup.gd` | Writes `user://ai/`: the address file, the bridge, and `Syncity.mcpb` for the Claude app. |
| `ui/ai_page.gd` | The page in the menu. |

**Rules to keep**
- Listen on `127.0.0.1` only. Ask for the secret on every call; it is new each time the player switches on.
- Refuse anything with an `Origin` header, so no web page can reach the game.
- Never add a tool that takes a file name, a web address or a command, or one that uses cheats.
- To add a tool: describe it in `ai_tools.json`, carry it out in `ai_tools.gd`, and give it a line in `AiPlayer.DOING`. `tests/test_ai_player.gd` checks that the three agree.
