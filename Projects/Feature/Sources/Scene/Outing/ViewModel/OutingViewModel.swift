//
//  OutingViewModel.swift
//  Feature
//
//  Created by 김준표 on 2/25/26.
//  Copyright © 2026 HARIBO. All rights reserved.
//

import Moya
import Service
import Foundation

struct OutingListData {
    let id: Int
    let profileImageURL: String?
    let name: String
    let grade: Int
    let department: String
    let outingTime: String
}

public final class OutingViewModel: BaseViewModel {
    private let outingProvider = MoyaProvider<OutingServices>()
    private let studentCouncilProvider = MoyaProvider<StudentCouncilServices>()

    var outingList: [OutingListResponse] = []
    var outingListDatas: [OutingListData] = []
    
    var outingSearchList: [OutingSearchResponse] = []
    var outingSearchListDatas: [OutingListData] = []
    
    func getOutingList(isRetry: Bool = false, completion: @escaping () -> Void) {
        outingProvider.request(.outingList(authorization: accessToken)) { response in
            switch response {
            case .success(let result):
                switch result.statusCode {
                case 200:
                    do {
                        let decoded = try JSONDecoder().decode(OutingListModel.self, from: result.data)
                        self.outingList = decoded.students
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
                        print(String(describing: error))
                    }
                case 401 where !isRetry:
                    self.gomsRefreshToken.tokenReissuance() { success in
                        guard success else {
                            DispatchQueue.main.async { completion() }
                            return
                        }
                        self.getOutingList(isRetry: true, completion: completion)
                    }
                    return
                case 404:
                    // 외출한 사람이 없는 경우
                    self.outingList = []
                    self.outingListDatas = []
                default:
                    print(result)
                }
            case .failure(let err):
                print(err.localizedDescription)
            }
            DispatchQueue.main.async { completion() }
        }
    }

    func searchStudent(searchString: String, isRetry: Bool = false, completion: @escaping () -> Void) {
        outingProvider.request(.outingSearch(name: searchString, authorization: accessToken)) { response in
            switch response {
            case .success(let result):
                switch result.statusCode {
                case 200:
                    do {
                        let decoded = try JSONDecoder().decode(OutingSearchModel.self, from: result.data)
                        self.outingSearchList = decoded.students
                        self.outingSearchListDatas = self.outingSearchList.map {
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
                        print(String(describing: error))
                    }
                case 401 where !isRetry:
                    self.gomsRefreshToken.tokenReissuance() { success in
                        guard success else {
                            DispatchQueue.main.async { completion() }
                            return
                        }
                        self.searchStudent(searchString: searchString, isRetry: true, completion: completion)
                    }
                    return
                case 404:
                    self.outingSearchList = []
                    self.outingSearchListDatas = []
                default:
                    print(result)
                }
            case .failure(let err):
                print(err.localizedDescription)
            }
            DispatchQueue.main.async { completion() }
        }
    }
    
    func deleteOutingStudent(user: OutingListData, isRetry: Bool = false, completion: @escaping () -> Void) {
        let deleteStudent = user.id

        studentCouncilProvider.request(
            .statusIn(authorization: accessToken, memberId: deleteStudent)
        ) { response in
            switch response {
            case .success(let result):
                let statusCode = result.statusCode
                switch statusCode {
                case 200, 205:
                    completion()

                case 400:
                    print("잘못된 요청")

                case 401:
                    if isRetry {
                        print("재시도 실패 (deleteOutingStudent)")
                        return
                    }
                    self.gomsRefreshToken.tokenReissuance() { success in
                        if success {
                            self.deleteOutingStudent(user: user, isRetry: true, completion: completion)
                        }
                    }

                case 403:
                    print("권한 없음 / 외출 불가 상태")

                case 409:
                    print("이미 외출 중이 아님")

                case 500:
                    print("서버 내부 에러")

                default:
                    print("알 수 없는 응답: \(statusCode)")
                }
            case .failure(let err):
                print("외출자 삭제 중 오류 발생: \(err.localizedDescription)")
            }
        }
    }

    func forceOutingStudent(user: OutingListData, isRetry: Bool = false, completion: @escaping () -> Void) {
        let forceOutingStudent = user.id

        studentCouncilProvider.request(
            .statusIn(authorization: accessToken, memberId: forceOutingStudent)
        ) { response in
            switch response {
            case .success(let result):
                let statusCode = result.statusCode
                switch statusCode {
                case 200, 205:
                    completion()

                case 400:
                    print("QR 만료 또는 요청 값 오류")

                case 401:
                    if isRetry {
                        print("재시도 실패 (forceOutingStudent)")
                        return
                    }
                    self.gomsRefreshToken.tokenReissuance() { success in
                        if success {
                            self.forceOutingStudent(user: user, isRetry: true, completion: completion)
                        }
                    }

                case 403:
                    print("외출 불가 상태 (CANNOT_OUTING)")

                case 409:
                    print("이미 외출 중")

                case 500:
                    print("서버 내부 에러")

                default:
                    print("알 수 없는 응답: \(statusCode)")
                }
            case .failure(let err):
                print("외출자 외출 중 오류 발생: \(err.localizedDescription)")
            }
        }
    }
}
