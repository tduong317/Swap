import { execSync } from "child_process";
import * as dotenv from "dotenv";
dotenv.config();

async function main() {
  try {
    console.log("🚀 Building and publishing Move package...");

    // Build & publish move package on Sui Devnet
    const output = execSync("sui client publish --gas-budget 100000000", {
      encoding: "utf-8",
    });

    console.log(output);

    // Try to extract the package ID automatically
    const packageIdMatch = output.match(/Published Package: (\S+)/);
    if (packageIdMatch) {
      const packageId = packageIdMatch[1];
      console.log("✅ PACKAGE_ID:", packageId);
      console.log(
        "\n📦 Hãy sao chép giá trị này và cập nhật vào file ts/.env:\nPACKAGE_ID=" +
          packageId
      );
    } else {
      console.warn(
        "⚠️ Không tìm thấy PACKAGE_ID trong output. Hãy kiểm tra log thủ công."
      );
    }
  } catch (error: any) {
    console.error("❌ Lỗi khi publish Move package:", error.message);
  }
}

main();
