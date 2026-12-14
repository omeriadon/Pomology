import Foundation

func sizeText(_ sizes: [Int]) -> String {
	"\(sizes.map(String.init).formatted(.list(type: .and))) mm"
}
