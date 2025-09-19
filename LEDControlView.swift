import SwiftUI
import CoreBluetooth

struct LEDControlView: View {
    @StateObject private var bleManager = BLEManager()
    @State private var showingDeviceList = false
    
    var body: some View {
        VStack(spacing: 30) {
            // Header
            VStack(spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 60))
                    .foregroundColor(bleManager.deviceLEDState ? .yellow : .gray)
                    .animation(.easeInOut(duration: 0.3), value: bleManager.deviceLEDState)
                
                Text("LED Controller")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Xiao nRF52840 Sense")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 40)
            
            // Connection Status
            VStack(spacing: 15) {
                HStack {
                    Circle()
                        .fill(bleManager.isConnected ? Color.green : Color.red)
                        .frame(width: 12, height: 12)
                    
                    Text(bleManager.connectionStatus)
                        .font(.headline)
                        .foregroundColor(bleManager.isConnected ? .green : .primary)
                }
                
                if let errorMessage = bleManager.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            .padding(.horizontal)
            
            Spacer()
            
            // LED Control Buttons
            if bleManager.isConnected {
                VStack(spacing: 20) {
                    Text("LED Control")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    HStack(spacing: 30) {
                        // LED ON Button
                        Button(action: {
                            bleManager.turnLEDOn()
                        }) {
                            VStack(spacing: 8) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.system(size: 30))
                                Text("LED ON")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                Text("(True)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .foregroundColor(.white)
                            .frame(width: 120, height: 120)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [.green, .green.opacity(0.8)]),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .cornerRadius(20)
                            .scaleEffect(bleManager.deviceLEDState ? 1.05 : 1.0)
                            .shadow(color: .green.opacity(0.3), radius: bleManager.deviceLEDState ? 10 : 5)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .animation(.easeInOut(duration: 0.2), value: bleManager.deviceLEDState)
                        
                        // LED OFF Button
                        Button(action: {
                            bleManager.turnLEDOff()
                        }) {
                            VStack(spacing: 8) {
                                Image(systemName: "lightbulb")
                                    .font(.system(size: 30))
                                Text("LED OFF")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                Text("(False)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .foregroundColor(.white)
                            .frame(width: 120, height: 120)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [.red, .red.opacity(0.8)]),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .cornerRadius(20)
                            .scaleEffect(!bleManager.deviceLEDState ? 1.05 : 1.0)
                            .shadow(color: .red.opacity(0.3), radius: !bleManager.deviceLEDState ? 10 : 5)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .animation(.easeInOut(duration: 0.2), value: bleManager.deviceLEDState)
                    }
                    
                    // Current State Indicator
                    HStack {
                        Text("Current State:")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text(bleManager.deviceLEDState ? "ON (True)" : "OFF (False)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(bleManager.deviceLEDState ? .green : .red)
                        
                        Button(action: {
                            bleManager.readLEDState()
                        }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.top, 10)
                }
                .padding()
            }
            
            Spacer()
            
            // Connection Button
            VStack(spacing: 15) {
                if !bleManager.isConnected {
                    Button(action: {
                        if bleManager.discoveredDevices.isEmpty {
                            bleManager.startScanning()
                        } else {
                            showingDeviceList = true
                        }
                    }) {
                        HStack {
                            if bleManager.isScanning {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.8)
                                Text("Scanning...")
                            } else if bleManager.discoveredDevices.isEmpty {
                                Image(systemName: "magnifyingglass")
                                Text("Scan for All Devices")
                            } else {
                                Image(systemName: "list.bullet")
                                Text("Select Device (\(bleManager.discoveredDevices.count) found)")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(12)
                    }
                    .disabled(bleManager.isScanning)
                    .padding(.horizontal)
                } else {
                    Button(action: {
                        bleManager.disconnect()
                    }) {
                        HStack {
                            Image(systemName: "xmark.circle")
                            Text("Disconnect")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red)
                        .cornerRadius(12)
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.bottom, 30)
        }
        .navigationTitle("LED Controller")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingDeviceList) {
            DeviceListView(bleManager: bleManager, isPresented: $showingDeviceList)
        }
    }
}

struct DeviceListView: View {
    @ObservedObject var bleManager: BLEManager
    @Binding var isPresented: Bool
    
    var body: some View {
        NavigationView {
            List {
                if bleManager.discoveredDevices.isEmpty {
                    VStack(spacing: 15) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        
                        Text("No devices found")
                            .font(.headline)
                            .foregroundColor(.gray)
                        
                        Text("Make sure your device is powered on and advertising. Look for devices marked as 'Likely Compatible'.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(bleManager.discoveredDevices, id: \.identifier) { device in
                        Button(action: {
                            bleManager.connect(to: device)
                            isPresented = false
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(device.name ?? "Unknown Device")
                                            .font(.headline)
                                            .foregroundColor(.primary)
                                        
                                        if bleManager.isLikelyCompatibleDevice(device) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.green)
                                                .font(.caption)
                                        }
                                    }
                                    
                                    Text(device.identifier.uuidString)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                
                                Spacer()
                                
                                if bleManager.isLikelyCompatibleDevice(device) {
                                    Text("Likely Compatible")
                                        .font(.caption2)
                                        .foregroundColor(.green)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.green.opacity(0.1))
                                        .cornerRadius(8)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Select Device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Scan") {
                        bleManager.startScanning()
                    }
                    .disabled(bleManager.isScanning)
                }
            }
        }
    }
}

#Preview {
    NavigationView {
        LEDControlView()
    }
}
