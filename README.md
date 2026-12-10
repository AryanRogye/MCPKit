# MCPKit

Ok. Have u ever wanted to implement an MCP Server into your app but it got wayyyyyyyy too complicated?
MCPKit makes this super easy for you. Well...... Kinda.

## Table of Contents

- [The End Result](#the-end-result)
- [Installation](#installation)
- [1. Define Your Tools](#1-define-your-tools)
- [2. Create The Manager](#2-create-the-manager)
- [3. Write Your Handlers](#3-write-your-handlers)
- [4. Register Your Actions](#4-register-your-actions)
- [5. Start the Server](#5-start-the-server)
- [Settings UI (Optional)](#settings-ui-optional)
- [Bearer Token](#bearer-token)
  - [Connecting Your Agent](#connecting-your-agent)
    - [Codex](#codex)
    - [Claude Code](#claude-code)
    - [Antigravity](#antigravity-but-this-isnt-tested-i-dont-have-this)

## The End Result

the whole "selling point" is that it'll look like this at the end:

```swift
import MCPKit

let mcpManager = MCPManager(
    serverName: "YourAppMCP",
    serverVersion: "1.0.0",
    bearerKeychainTokenServiceName: "com.yourcompany.YourApp.MCP",
    tools: [.focusTab, .typeIntoElement, .listTabs]
)

mcpManager.registerAction(
    for: Tool[.focusTab].id,
    action: handleFocusTab
)

mcpManager.startIfEnabled()
```

## Installation

```swift
.package(url: "https://github.com/AryanRogye/MCPKit.git", branch: "main")
```

Or in Xcode: **File → Add Package Dependencies**, paste the URL, and set the dependency rule to **Branch** → `main`.

## 1. Define Your Tools

Ok so first you need to define your tools. Basically the functions the agent will call.
```swift

import MCPKit

extension Tool.Keys {
    /// A tool with a single required parameter
    static let focusTab = Tool.Keys.init(
        named: "FocusTab",
        description: "Selects the specified tab, waking it if it is hibernated.",
        icon: "rectangle.on.rectangle",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to select"),
        required:  "ID"
    )
    /// A tool with multiple required parameters
    static let typeIntoElement = Tool.Keys.init(
        named: "TypeIntoElement",
        description:
        """
        Types into an input, textarea, or editable element using an element ID from `GetElementsOnTab`.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "keyboard",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the editable element"),
        .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
        .init(name: "text", type: "string", description: "The text to type into the element"),
        .init(name: "clearFirst", type: "boolean", description: "True to replace existing text, false to append"),
        .init(name: "pressEnter", type: "boolean", description: "Whether to send Enter key events after typing"),
        required: "ID", "mcp-id", "text", "clearFirst", "pressEnter"
    )
    /// A tool that doesn't require any arguments
    static let listTabs = Tool.Keys.init(
        named: "ListTabs",
        description: "Lists regular and pinned tabs with their IDs, titles, URLs, and status.",
        icon: "square.on.square"
    )
    ...
}
```

## 2. Create The Manager

Now u just have to init the `MCPManager`

```swift

import MCPKit

class AppDelegate: NSObject, NSApplicationDelegate {

    public lazy var mcpManager = MCPManager(
        serverName: "YourAppMCP",
        serverVersion: "1.0.0",
        instructions: """
        # YourAppMCP controls YourApp.

        Call `ListTabs` first to get tab IDs before using other tools.
        """,
        bearerKeychainTokenServiceName: "com.yourcompany.YourApp.MCP",
        tools: [
            .focusTab, .typeIntoElement, .listTabs
        ]
    )

}
```

- `serverName` / `serverVersion`: what the agent sees your server as.
- `instructions` (optional): tips the agent reads when it connects, like which tool to call first.
- `bearerKeychainTokenServiceName`: the keychain service your bearer token is saved under. Make it unique to your app (your bundle ID works great) so it doesn't clash with other apps using MCPKit.

## 3. Write Your Handlers

Now... it gets a bit complicated but not too much, you want to create the functions the agent will call
these will have just 1 parameter `CallTool.Parameters` and a return value of `CallTool.Result`

```swift

import MCPKit

private func handleFocusTab(params: CallTool.Parameters) async -> CallTool.Result {
    if let id = params.arguments?["ID"]?.stringValue {
        let focused = await MainActor.run {
            self.tabManager.focusTab(id)
        }
        return .init(
            content: [.text(text: "Focused: \(focused ? "True" : "False")", annotations: .none, _meta: .none)],
            isError: !focused
        )
    } else {
        return paramError(params: "ID")
    }
}
private func handleTypeIntoElement(params: CallTool.Parameters) async throws -> CallTool.Result {
    if let tabID = params.arguments?["ID"]?.stringValue,
        let mcp_id = params.arguments?["mcp-id"]?.stringValue,
        let text = params.arguments?["text"]?.stringValue,
        let clearFirst = params.arguments?["clearFirst"]?.boolValue,
        let pressEnter = params.arguments?["pressEnter"]?.boolValue {
        let result = try await self.tabManager.typeTextIntoInput(tabID: tabID, mcpId: mcp_id, text: text, clearFirst: clearFirst, pressEnter: pressEnter)
        if let result {
            return .init(
                content: [.text(text: result, annotations: .none, _meta: .none)],
                isError: pageResultFailed(result)
            )
        } else {
            return .init(
                content: [.text(text: "Error Running Javascript", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    } else {
        return paramError(params: "ID, mcp-id, text, clearFirst, or pressEnter")
    }
}
private func handleListTabs(params: CallTool.Parameters) async -> CallTool.Result {
    let tabs = await MainActor.run {
        self.tabManager.getDescription()
    }

    if tabs.isEmpty {
        return .init(
            content: [
                .text(text: "Tabs is empty.", annotations: .none, _meta: .none)
            ],
            isError: false
        )
    } else {
        let content: [Tool.Content] = tabs.map {
            .text(text: $0, annotations: .none, _meta: .none)
        }

        return .init(
            content: content,
            isError: false
        )
    }
}
```

## 4. Register Your Actions

see not too hard. You just have to make sure the params match with what u have it set with
now is the fun part!!

all you need to do is let the `MCPManager` know that when a certain tool is called which function it will run

```swift

import MCPKit

mcpManager.registerAction(
    for: Tool[.focusTab].id,
    action: handleFocusTab
)
mcpManager.registerAction(
    for: Tool[.typeIntoElement].id,
    action: handleTypeIntoElement
)
mcpManager.registerAction(
    for: Tool[.listTabs].id,
    action: handleListTabs
)
```

## 5. Start the Server

Then u just need to start it!!!

```swift
mcpManager.startIfEnabled()
```

## Settings UI (Optional)

u can set the `MCPManager.mcpIP` and `MCPManager.mcpPort` manually but if u want to maybe show it in a SwiftUI view u can do:

```swift

import SwiftUI
import MCPKit

struct MCPSettings: View {
    @Environment(MCPManager.self) var mcpManager

    @State private var editedIP = ""
    @State private var editedPort = ""
    @State private var validationError: String?

    private var hasChanges: Bool {
        editedIP != mcpManager.mcpIP ||
        editedPort != String(mcpManager.mcpPort)
    }

    var body: some View {
        @Bindable var mcpManager = mcpManager

        VStack {
            Toggle("Enable MCP Server", isOn: $mcpManager.isEnabled)
                .toggleStyle(.switch)

            VStack(alignment: .leading, spacing: 12) {
                TextField(
                    "Host:",
                    text: $editedIP,
                    prompt: Text("127.0.0.1")
                )
                .textFieldStyle(.roundedBorder)

                TextField(
                    "Port:",
                    text: $editedPort,
                    prompt: Text("8080")
                )
                .textFieldStyle(.roundedBorder)

                if let error = validationError ?? mcpManager.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack {
                    Spacer()

                    Button("Save") {
                        saveSettings()
                    }
                    .disabled(!hasChanges)
                }
            }
        }
        .onAppear {
            editedIP = mcpManager.mcpIP
            editedPort = String(mcpManager.mcpPort)
        }
    }

    private func saveSettings() {
        guard let port = Int(editedPort),
            (1024...65535).contains(port) else {
            validationError = "Port must be between 1024 and 65535."
            return
        }

        guard !editedIP.trimmingCharacters(in: .whitespaces).isEmpty else {
            validationError = "Host cannot be empty."
            return
        }

        validationError = nil

        mcpManager.mcpIP = editedIP
        mcpManager.mcpPort = port
    }
}
```

## Bearer Token

The interesting part is that a bearer token is already generated for you inside of `mcpManager.bearerToken`
all you have to do if u want to reset it is just call `mcpManager.loadNewBearerToken()`

I'm sure u can figure out how to put this into the UI

### Connecting Your Agent

idk maybe u can let the user open this in their config file

### Codex
```toml
[mcp_servers.YourAppName]
url = "http://MCPManager.ip:MCPManager.port/mcp"
http_headers = { Authorization = "Bearer MCPManager.bearerToken" }
```

### Claude Code
```json
"mcpServers": {
    "YourAppName": {
        "type": "http",
        "url": "http://MCPManager.ip:MCPManager.port/mcp",
        "headers": {
            "Authorization": "Bearer MCPManager.bearerToken"
        }
    }
},
```
### Antigravity (But this isnt tested. I dont have this)

```json
"mcpServers": {
    "YourAppName": {
        "url": "http://MCPManager.ip:MCPManager.port/mcp",
        "headers": {
            "Authorization": "Bearer MCPManager.bearerToken"
        }
    }
}
```

I really hope u know that "http://MCPManager.ip:MCPManager.port/mcp" means the ip u set and the port....
