//
//  MainViewModel.swift
//  Feature
//
//  Created by 김준표 on 2/25/26.
//  Copyright © 2026 HARIBO. All rights reserved.
//

import Moya
import Service
import Foundation

struct LatecomerData {
    let profileImageURL: String?
    let name: String
    let grade: Int
    let department: String
}

struct ProfileData {
    let profileUrl: String?
    let name: String
    let grade: Int
    let department: String
    let authority: String
    let status: String
    let lateCount: Int
}

public final class MainViewModel: BaseViewModel {
    private let isTestMode = false
    private let lateProvider = MoyaProvider<LateService>()
    private let outingProvider = MoyaProvider<OutingServices>()
    private let profileProvider = MoyaProvider<ProfileServices>()
    private let providerMember = MoyaProvider<MemberServices>()
    
    var lateList: [LatecomerResponse] = []
    var lateListDatas: [LatecomerData] = []
    
    var outingList: [OutingListResponse] = []
    var outingListDatas: [OutingListData] = []
    
    var profileData: ProfileData?
        
    override init() {
        self.profileData = nil
    }
    
    func getLateList(isRetry: Bool = false, completion: @escaping () -> Void) {
        lateProvider.request(.lateRank(authorization: accessToken)) { response in
            switch response {
            case .success(let result):
                if result.statusCode == 401 && !isRetry {
                    self.gomsRefreshToken.tokenReissuance() { [weak self] success in
                        guard let self = self, success else {
                            DispatchQueue.main.async { completion() }
                            return
                        }
                        self.getLateList(isRetry: true, completion: completion)
                    }
                    return
                }

                if result.statusCode == 200 {
                    let responseData = result.data
                    do {
                    let responseModel = try JSONDecoder().decode(LatecomerModel.self, from: responseData)
                    self.lateList = responseModel.students
                    self.lateListDatas = self.lateList.map {
                        LatecomerData(
                            profileImageURL: $0.profileImageUrl,
                            name: $0.name,
                            grade: $0.grade,
                            department: $0.department
                        )
                    }
                    } catch {
                        // Keep the previous list when the response cannot be decoded.
                    }
                }
            case .failure:
                break
            }
            DispatchQueue.main.async { completion() }
        }
    }

    func getOutingList(isRetry: Bool = false, completion: @escaping () -> Void) {
        outingProvider.request(.outingList(authorization: accessToken)) { response in
            switch response {
            case .success(let result):
                if result.statusCode == 401 && !isRetry {
                    self.gomsRefreshToken.tokenReissuance() { [weak self] success in
                        guard let self = self, success else {
                            DispatchQueue.main.async { completion() }
                            return
                        }
                        self.getOutingList(isRetry: true, completion: completion)
                    }
                    return
                }

                if result.statusCode == 200 {
                    let responseData = result.data
                    do {
                    let responseModel = try JSONDecoder().decode(OutingListModel.self, from: responseData)
                    self.outingList = responseModel.students
                    self.outingListDatas = self.outingList.map {
                        OutingListData(
                            id: $0.memberId,
                            profileImageURL: $0.profileImageUrl,
                            name: $0.name,
                            grade: $0.grade,
                            department: $0.department,
                            outingTime: $0.outingAt
                        )
                    }
                    } catch {
                        // Keep the previous list when the response cannot be decoded.
                    }
                }
            case .failure:
                break
            }
            DispatchQueue.main.async { completion() }
        }
    }

    func getProfile(completion: @escaping (String?) -> Void) {
        let group = DispatchGroup()

        var name: String = ""
        var grade: Int = 0
        var department: String = ""
        var authority: String = ""
        var status: String = ""
        var lateCount: Int = 0

        
        group.enter()
        self.profileProvider.request(.getProfile(authorization: accessToken)) { result in
            switch result {
            case .success(let response):
                switch response.statusCode {
                case 200:
                    if let data = try? JSONDecoder().decode(ProfileResponseDTO.self, from: response.data) {
                        name = data.name
                        authority = data.role
                    }
                case 401:
                    self.gomsRefreshToken.tokenReissuance() { _ in }
                default:
                    break
                }
            case .failure(let error):
                break
            }
            group.leave()
        }

      
        group.enter()
        self.outingProvider.request(.outingStatus(authorization: accessToken)) { result in
            switch result {
            case .success(let response):
                switch response.statusCode {
                case 200:
                    if let data = try? JSONDecoder().decode(OutingStatusResponse.self, from: response.data) {
                        status = data.status
                        grade = data.grade
                        department = data.department
                        lateCount = data.lateCount
                    }
                case 401:
                    self.gomsRefreshToken.tokenReissuance() { _ in }
                case 500:
                    break
                default:
                    break
                }
            case .failure(let error):
                break
            }
            group.leave()
        }

        group.notify(queue: .main) {
            self.profileData = ProfileData(
                profileUrl: nil,
                name: name,
                grade: grade,
                department: department,
                authority: authority,
                status: status,
                lateCount: lateCount
            )
            DispatchQueue.main.async {
                completion(authority)
            }
        }
    }
}
