# Architecture

This project follows a lightweight MVVM structure:

- `App`: application entry point, global state, configuration, and app-level errors.
- `Models`: plain domain and persistence types used by the UI and services.
- `Views`: SwiftUI screens, onboarding flows, navigation, reusable components, and theme.
- `ViewModels`: observable presentation state and user-intent handling for each feature.
- `Services`: API, Firebase, OCR, PDF, notifications, and scanner integrations.
- `Resources`: asset catalogs and bundled configuration files.
- `Documentation`: architecture and product notes.

Views depend on view models, view models coordinate models and services, and services do not depend on SwiftUI views. Xcode uses a filesystem-synchronized source group, so this directory structure is also reflected automatically in the project navigator.
