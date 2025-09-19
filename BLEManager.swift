import Foundation
import CoreBluetooth
import Combine

class BLEManager: NSObject, ObservableObject {
    private var centralManager: CBCentralManager!
    private var connectedPeripheral: CBPeripheral?
    private var ledCharacteristic: CBCharacteristic?
    
    @Published var isConnected = false
    @Published var isScanning = false
    @Published var discoveredDevices: [CBPeripheral] = []
    @Published var connectionStatus = "Disconnected"
    @Published var errorMessage: String?
    @Published var deviceLEDState: Bool = false
    
    // Custom LED Service UUIDs matching the nRF52840 firmware
    private let serviceUUID = CBUUID(string: "12345678-1234-1234-1234-123456789ABC")
    private let characteristicUUID = CBUUID(string: "12345678-1234-1234-1234-123456789ABD")
    
    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    func startScanning() {
        guard centralManager.state == .poweredOn else {
            errorMessage = "Bluetooth is not available"
            return
        }
        
        isScanning = true
        discoveredDevices.removeAll()
        connectionStatus = "Scanning..."
        
        // Scan for all BLE devices
        centralManager.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        
        // Stop scanning after 10 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            self.stopScanning()
        }
    }
    
    func stopScanning() {
        centralManager.stopScan()
        isScanning = false
        if !isConnected {
            connectionStatus = "Scan complete"
        }
    }
    
    func connect(to peripheral: CBPeripheral) {
        connectedPeripheral = peripheral
        connectionStatus = "Connecting..."
        centralManager.connect(peripheral, options: nil)
    }
    
    func disconnect() {
        guard let peripheral = connectedPeripheral else { return }
        centralManager.cancelPeripheralConnection(peripheral)
    }
    
    func sendLEDCommand(_ isOn: Bool) {
        guard let characteristic = ledCharacteristic,
              let peripheral = connectedPeripheral else {
            errorMessage = "Device not connected or characteristic not found"
            return
        }
        
        // Send single byte: 1 for LED ON, 0 for LED OFF (matching firmware expectation)
        let command: UInt8 = isOn ? 1 : 0
        let data = Data([command])
        
        peripheral.writeValue(data, for: characteristic, type: .withResponse)
    }
    
    func turnLEDOn() {
        sendLEDCommand(true)
    }
    
    func turnLEDOff() {
        sendLEDCommand(false)
    }
    
    func readLEDState() {
        guard let characteristic = ledCharacteristic,
              let peripheral = connectedPeripheral else {
            errorMessage = "Device not connected or characteristic not found"
            return
        }
        
        peripheral.readValue(for: characteristic)
    }
    
    func isLikelyCompatibleDevice(_ peripheral: CBPeripheral) -> Bool {
        // Check if device name suggests it might be compatible
        if let name = peripheral.name?.lowercased() {
            return name.contains("xiao") || 
                   name.contains("nrf") ||
                   name.contains("nordic") ||
                   name.contains("led")
        }
        return false
    }
}

// MARK: - CBCentralManagerDelegate
extension BLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            connectionStatus = "Bluetooth ready"
        case .poweredOff:
            connectionStatus = "Bluetooth is off"
            errorMessage = "Please turn on Bluetooth"
        case .unauthorized:
            connectionStatus = "Bluetooth unauthorized"
            errorMessage = "Please allow Bluetooth access in Settings"
        case .unsupported:
            connectionStatus = "Bluetooth not supported"
            errorMessage = "This device doesn't support Bluetooth"
        default:
            connectionStatus = "Bluetooth unavailable"
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        // Add all discovered devices
        if !discoveredDevices.contains(peripheral) {
            discoveredDevices.append(peripheral)
        }
    }
    
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        connectionStatus = "Connected to \(peripheral.name ?? "Unknown Device")"
        peripheral.delegate = self
        peripheral.discoverServices([serviceUUID])
    }
    
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectionStatus = "Failed to connect"
        errorMessage = error?.localizedDescription ?? "Unknown connection error"
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        connectionStatus = "Disconnected"
        connectedPeripheral = nil
        ledCharacteristic = nil
        
        if let error = error {
            errorMessage = "Disconnected with error: \(error.localizedDescription)"
        }
    }
}

// MARK: - CBPeripheralDelegate
extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            errorMessage = "Error discovering services: \(error.localizedDescription)"
            return
        }
        
        guard let services = peripheral.services else { return }
        
        for service in services {
            if service.uuid == serviceUUID {
                peripheral.discoverCharacteristics([characteristicUUID], for: service)
            }
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error = error {
            errorMessage = "Error discovering characteristics: \(error.localizedDescription)"
            return
        }
        
        guard let characteristics = service.characteristics else { return }
        
        for characteristic in characteristics {
            if characteristic.uuid == characteristicUUID {
                ledCharacteristic = characteristic
                connectionStatus = "Ready to control LED"
                
                // Read initial LED state
                readLEDState()
            }
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error = error {
            errorMessage = "Error writing to characteristic: \(error.localizedDescription)"
        } else {
            // After successful write, read the current state to confirm
            readLEDState()
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error = error {
            errorMessage = "Error reading characteristic: \(error.localizedDescription)"
            return
        }
        
        guard let data = characteristic.value, data.count > 0 else {
            errorMessage = "No data received from characteristic"
            return
        }
        
        // Read LED state (0 = off, 1 = on)
        let state = data[0]
        deviceLEDState = (state == 1)
        
        // Clear any previous error messages when we successfully read state
        errorMessage = nil
    }
}
