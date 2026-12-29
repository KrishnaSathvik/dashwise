import Foundation
import Testing
@testable import DashwiseKit

// MARK: VIN. Only made-up or published example numbers, never a real person's car.

@Test func vinCleaning() throws {
    #expect(VIN("1m8gdm9axkp042788")?.text == "1M8GDM9AXKP042788")
    #expect(VIN(" 1M8GD M9AXK-P042788\n")?.text == "1M8GDM9AXKP042788")
    #expect(VIN("IM8GDM9AXKPO42788")?.text == "1M8GDM9AXKP042788")
    #expect(VIN("1M8GDM9AXKPQ42788")?.text == "1M8GDM9AXKP042788")
    #expect(VIN("1M8GDM9AXKP04278") == nil)
    #expect(VIN("1M8GDM9AXKP0427881") == nil)
    #expect(VIN("1M8GDM9AXKP04278$") == nil)
    #expect(VIN("") == nil)
}

@Test func vinCheckCharacter() throws {
    #expect(VIN("1M8GDM9AXKP042788")?.isLikelyReal == true)
    #expect(VIN("11111111111111111")?.isLikelyReal == true)
    #expect(VIN("5GZCZ43D13S812715")?.isLikelyReal == true)
    #expect(VIN("1M8GDM9AXKP042789")?.isLikelyReal == false)
    #expect(VIN("WP0ZZZ99ZTS392124")?.isLikelyReal == false)
}

@Test func vinYear() throws {
    #expect(VIN("1M8GDM9AXKP042788")?.modelYear(asOf: 2026) == 1989)
    #expect(VIN("5GZCZ43D13S812715")?.modelYear(asOf: 2026) == 2003)
    #expect(VIN("5YJXCCE45GFS01231")?.modelYear(asOf: 2026) == 2016)
    #expect(VIN("5YJXCCE45VFS01231")?.modelYear(asOf: 2026) == 2027)
    #expect(VIN("5YJXCCE455FS01231")?.modelYear(asOf: 2026) == 2005)   // 2035 isn't possible yet
    #expect(VIN("5YJXCCE45UFS01231")?.modelYear(asOf: 2026) == nil)
}

@Test func vinInAPhoto() {
    #expect(VIN.find(in: "MFD BY EXAMPLE MOTORS\nVIN: 1M8GDM9AXKP042788\nGVWR 4500 LB").map(\.text) == ["1M8GDM9AXKP042788"])
    #expect(VIN.find(in: "1M8GDM 9AXKP 042788").map(\.text) == ["1M8GDM9AXKP042788"])
    #expect(VIN.find(in: "*1M8GDM9AXKP042788*").count == 1)
    #expect(VIN.find(in: "I1M8GDM9AXKP042788").map(\.text) == ["1M8GDM9AXKP042788"])   // barcode prefix
    #expect(VIN.find(in: "1M8GDM9AXKP042789\n5GZCZ43D13S812715").map(\.text) == ["5GZCZ43D13S812715", "1M8GDM9AXKP042789"])
    #expect(VIN.find(in: "1M8GDM9AXKP042788 1M8GDM9AXKP042788").count == 1)
    #expect(VIN.find(in: "INTERNATIONALIZED CONGRATULATIONSXX\nTIRE P215/55R17 93V").isEmpty)
    #expect(VIN.find(in: "").isEmpty)
}

@Test func vinLookupAddress() throws {
    let vin = try #require(VIN("5YJXCCE45GFS01231"))
    #expect(vin.lookupURL.absoluteString == "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/5YJXCCE45GFS01231?format=json")
}

// Field names and values as NHTSA answered for its own examples, cut down to the fields used.
private let modelX = #"{"Count":1,"Message":"Results returned successfully.","SearchCriteria":"VIN(s): 5YJXCCE45GFS01231","Results":[{"Make":"TESLA","Model":"Model X","ModelYear":"2016","Trim":"","Series":"","DisplacementL":"","EngineCylinders":"","DriveType":"","FuelTypePrimary":"Electric","ElectrificationLevel":"BEV (Battery Electric Vehicle)","BedType":"Not Applicable","ErrorCode":"3,14","ErrorText":"3 - VIN corrected, error in one position (assuming Check Digit is correct);"}]}"#
private let x3 = #"{"Count":1,"Message":"Results returned successfully.","SearchCriteria":"VIN(s): 5UXWX7C5*BA","Results":[{"Make":"BMW","Model":"X3","ModelYear":"2011","Trim":"xDrive35i","Series":"","DisplacementL":"3.0","EngineCylinders":"6","EngineHP":"300","DriveType":"AWD/All-Wheel Drive","FuelTypePrimary":"Gasoline","FuelTypeSecondary":"","ElectrificationLevel":"","ErrorCode":"6","ErrorText":"6 - Incomplete VIN"}]}"#

@Test func decodedElectricCar() throws {
    let car = try DecodedVIN(data: Data(modelX.utf8))
    #expect(car.make == "Tesla" && car.model == "Model X" && car.year == 2016)
    #expect(car.fuel == .electric)
    #expect(car.engine == nil && car.trim == nil && car.drive == nil)
    #expect(!car.isExact)
}

@Test func decodedGasCar() throws {
    let car = try DecodedVIN(data: Data(x3.utf8))
    #expect(car.make == "BMW" && car.model == "X3" && car.trim == "xDrive35i")
    #expect(car.engine == "3.0 liter, 6 cylinders")
    #expect(car.drive == "All-wheel drive" && car.fuel == .gas)
    #expect(!car.isExact)
}

@Test func decodedOddities() throws {
    func car(_ fields: String) throws -> DecodedVIN { try DecodedVIN(data: Data(#"{"Results":[{\#(fields)}]}"#.utf8)) }
    let mixed = try car(#""Make":"HONDA","Model":"CR-V","ModelYear":2024,"DisplacementL":"1.993","EngineCylinders":null,"FuelTypePrimary":"Gasoline","ElectrificationLevel":"Strong HEV (Hybrid Electric Vehicle)","ErrorCode":"0""#)
    #expect(mixed.year == 2024 && mixed.engine == "2.0 liter" && mixed.fuel == .hybrid && mixed.isExact)
    #expect(throws: DecodedVIN.Problem.unknownCar) { try car(#""Make":"","ErrorCode":"8","ErrorText":"8 - No detailed data available currently""#) }
    #expect(throws: DecodedVIN.Problem.notReadable) { try DecodedVIN(data: Data("<html>busy</html>".utf8)) }
    #expect(throws: DecodedVIN.Problem.notReadable) { try DecodedVIN(data: Data(#"{"Results":[]}"#.utf8)) }
}

@Test func carNames() {
    #expect(["NISSAN", "BMW", "MERCEDES-BENZ", "LAND ROVER", "MCLAREN", "Kia"].map(CarName.make) == ["Nissan", "BMW", "Mercedes-Benz", "Land Rover", "McLaren", "Kia"])
    #expect(["MODEL Y", "ALTIMA", "CR-V", "GLC", "Model X"].map(CarName.model) == ["Model Y", "Altima", "CR-V", "GLC", "Model X"])
}

// MARK: Recalls

// Same fields, numbers and dates as NHTSA's answers for a 2019 Altima, a 2024 CR-V and a 2023 Model Y. The long texts are shortened.
private let recalls = #"""
{"Count":4,"Message":"Results returned successfully","results":[
{"Manufacturer":"Nissan North America, Inc.","NHTSACampaignNumber":"19V316000","parkIt":false,"parkOutSide":false,"overTheAirUpdate":false,"ReportReceivedDate":"18/04/2019","Component":"FUEL SYSTEM, GASOLINE:DELIVERY:FUEL PUMP","Summary":"Example summary\r\n of a fuel leak.  FMVSS 301.","Consequence":"A fuel leak can cause a fire.","Remedy":"Dealers will inspect it, free of charge.","Notes":"","ModelYear":"2019","Make":"NISSAN","Model":"ALTIMA"},
{"Manufacturer":"Nissan North America, Inc.","NHTSACampaignNumber":"23V628000","parkIt":false,"parkOutSide":false,"overTheAirUpdate":false,"ReportReceivedDate":"08/09/2023","Component":"BACK OVER PREVENTION: SENSING SYSTEM: CAMERA","Summary":"","Consequence":"","Remedy":"","ModelYear":"2019","Make":"NISSAN","Model":"ALTIMA"},
{"Manufacturer":"Honda (American Honda Motor Co.)","NHTSACampaignNumber":"24V744000","NHTSAActionNumber":"EA23003","parkIt":false,"parkOutSide":false,"overTheAirUpdate":false,"ReportReceivedDate":"04/10/2024","Component":"STEERING","Summary":"","Consequence":"","Remedy":"","ModelYear":"2024","Make":"HONDA","Model":"CR-V"},
{"Manufacturer":"Tesla, Inc.","NHTSACampaignNumber":"22V844000","parkIt":false,"parkOutSide":false,"overTheAirUpdate":true,"ReportReceivedDate":"15/11/2022","Component":"EXTERIOR LIGHTING:TAIL LIGHTS","Summary":"","Consequence":"","Remedy":"","ModelYear":"2023","Make":"TESLA","Model":"MODEL Y"}]}
"""#

private func day(_ text: String) -> String? {
    guard let date = Recall.date(text) else { return nil }
    return String(ISO8601DateFormatter().string(from: date).prefix(10))
}

@Test func recallList() throws {
    let list = try Recall.list(from: Data(recalls.utf8))
    #expect(list.map(\.id) == ["24V744000", "23V628000", "22V844000", "19V316000"])
    let pump = try #require(list.last)
    #expect(pump.component == "Fuel system, gasoline: delivery: fuel pump")
    #expect(pump.summary == "Example summary of a fuel leak. FMVSS 301.")
    #expect(pump.risk == "A fuel leak can cause a fire.")
    #expect(!pump.parkIt && !pump.parkOutside && !pump.overTheAir)
    #expect(list[2].overTheAir)
}

@Test func recallWarningsAndRepeats() throws {
    let text = #"{"results":[{"NHTSACampaignNumber":"1","Component":"AIR BAGS","parkIt":"Yes"},{"NHTSACampaignNumber":"1","Component":"SEAT BELTS","parkOutSide":true}]}"#
    let list = try Recall.list(from: Data(text.utf8))
    #expect(list.count == 1)
    #expect(list[0].parkIt && list[0].parkOutside)
    #expect(list[0].component == "Air bags, Seat belts")
    #expect(list[0].date == nil)
}

@Test func recallAnswersThatArentLists() throws {
    #expect(try Recall.list(from: Data(#"{"Count":0,"Message":"Results returned successfully","results":[]}"#.utf8)).isEmpty)
    #expect(throws: Recall.Problem.notReadable) { try Recall.list(from: Data(#"{"message":"Forbidden"}"#.utf8)) }
    #expect(throws: Recall.Problem.notReadable) { try Recall.list(from: Data(#"{"results":[{"Component":"TIRES"}]}"#.utf8)) }
}

@Test func recallDates() {
    #expect(day("18/04/2019") == "2019-04-18")
    #expect(day("04/10/2024") == "2024-10-04")
    #expect(day("04/18/2019") == "2019-04-18")
    #expect(day("2019-04-18T00:00:00") == "2019-04-18")
    #expect(day("/Date(1555560000000-0400)/") == "2019-04-18")
    #expect(day("31/02/2019") == nil)
    #expect(day("soon") == nil)
    #expect(day("") == nil)
}

@Test func recallAddressAndParts() {
    #expect(Recall.url(make: "Tesla", model: "Model Y", year: 2023).absoluteString == "https://api.nhtsa.gov/recalls/recallsByVehicle?make=tesla&model=model%20y&modelYear=2023")
    #expect(Recall.url(make: "Honda", model: "CR-V", year: 2024).query() == "make=honda&model=cr-v&modelYear=2024")
    #expect(Recall.tidy(component: "ELECTRICAL SYSTEM:ADAS:AUTONOMOUS/SELF DRIVING:SOFTWARE") == "Electrical system: ADAS: autonomous/self driving: software")
    #expect(Recall.tidy(component: "ELECTRICAL SYSTEM:12V/24V/48V BATTERY") == "Electrical system: 12V/24V/48V battery")
    #expect(Recall.tidy(component: "EQUIPMENT:LATCH/ANCHOR:") == "Equipment: latch/anchor")
    #expect(Recall.tidy(component: "Already written nicely: ABS") == "Already written nicely: ABS")
}
