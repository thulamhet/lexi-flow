# Architecture
AppContainer wires a main actor coordinator and SwiftUI panel to a Foundation capture use case. SystemIntegration owns global mouse monitoring, serialized AX IPC and optional clipboard access. Only values cross isolation boundaries.
