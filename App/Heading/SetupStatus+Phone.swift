/// The phone's copy for each location setup status. CarPlay and Shortcuts word their own.
extension DriveSessionController.SetupStatus {
  /// The compass screen's location notice, or nil when location needs nothing.
  var notice: String? {
    switch self {
    case .ready: nil
    case .permissionRequired: "Allow Location"
    case .denied: "Location access denied"
    case .restricted: "Location access is restricted"
    case .servicesDisabled: "Location Services is off"
    case .preciseLocationRequired: "Approximate location · Enable Precise Location"
    case .unavailable: "CarPlay travel direction unavailable"
    }
  }

  /// The notice in the compact layout, which shows it only when `notice` isn't nil.
  var compactNotice: String {
    switch self {
    case .ready: "Location Enabled"
    case .permissionRequired: "Allow Location"
    case .denied: "Location denied"
    case .restricted: "Location restricted"
    case .servicesDisabled: "Location Services off"
    case .preciseLocationRequired: "Approximate location"
    case .unavailable: "CarPlay unavailable"
    }
  }

  /// The status beside "Location" in Settings.
  var permissionValue: String {
    switch self {
    case .ready: "Allowed"
    case .permissionRequired: "Not Asked"
    case .denied: "Not Allowed"
    case .restricted: "Restricted"
    case .servicesDisabled: "Off"
    case .preciseLocationRequired: "Approximate"
    case .unavailable: "Unavailable"
    }
  }

  /// Whether iPhone Settings can change this status, so Settings offers to open it.
  var canOpenSettings: Bool {
    switch self {
    case .denied, .servicesDisabled, .preciseLocationRequired: true
    case .ready, .permissionRequired, .restricted, .unavailable: false
    }
  }
}
