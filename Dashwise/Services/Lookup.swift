import DashwiseKit
import Foundation

/// The two free services of the US road safety agency. Called only after the driver agrees.
enum Lookup {
    enum Problem: Error { case noConnection, notFound, busy }

    static func car(_ vin: VIN) async throws -> DecodedVIN {
        #if DEBUG
        if Launch.isStill, let car = try? DecodedVIN(data: Data(sampleCar.utf8)) { return car }
        #endif
        do { return try DecodedVIN(data: try await load(vin.lookupURL)) } catch let p as Problem { throw p } catch { throw Problem.notFound }
    }
    static func recalls(make: String, model: String, year: Int) async throws -> [Recall] {
        do { return try Recall.list(from: try await load(Recall.url(make: make, model: model, year: year))) } catch let p as Problem { throw p } catch { throw Problem.busy }
    }
    private static func load(_ url: URL) async throws -> Data {
        if Launch.isOffline { throw Problem.noConnection }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) } catch { throw Problem.noConnection }
        guard let code = (response as? HTTPURLResponse)?.statusCode else { throw Problem.busy }
        // The recall service answers 400 when it doesn't know the car.
        if code == 400 || code == 404 { throw Problem.notFound }
        guard code == 200 else { throw Problem.busy }
        return data
    }

    #if DEBUG
    static let sampleCar = #"{"Count":1,"Message":"Results returned successfully","Results":[{"Make":"NISSAN","Model":"Altima","ModelYear":"2019","Trim":"","DisplacementL":"2.5","EngineCylinders":"4","DriveType":"AWD/All-Wheel Drive","FuelTypePrimary":"Gasoline","ErrorCode":"0","ErrorText":"0 - VIN decoded clean. Check Digit (9th position) is correct"}]}"#
    #endif
}
